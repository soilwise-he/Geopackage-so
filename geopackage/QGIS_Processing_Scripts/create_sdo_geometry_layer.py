# -*- coding: utf-8 -*-
"""
QGIS Processing tool for creating a SoilDerivedObject geometry child layer.

The tool creates a new spatial table inside the GeoPackage used by the
``soilderivedobject`` layer currently loaded in the project. The geometry type
is selected from a drop-down list and the new table is registered in the
GeoPackage with EPSG:3035.

After Processing creates the table, QGIS loads it and a two-stage deferred
configuration performs the project-level setup. The workflow registers the
parent-child relation, configures the ``guid_soilderivedobject`` field as a
Relation Reference widget, enables the Open Form button, builds a Drag and Drop
attribute form, sets the feature display expression and adds the child relation
to the GEOMETRY section of the parent SoilDerivedObject form.

The deferred initialization is intentional: it allows QGIS to finish loading
the new provider before the relation-dependent widget and forms are applied.
The current project must contain a valid ``soilderivedobject`` vector layer with
a ``guid`` field and should be saved to preserve all project-level settings.
"""

import os
import re
import sqlite3

from qgis.PyQt.QtCore import QCoreApplication, QTimer
from qgis.core import (
    Qgis,
    QgsAttributeEditorContainer,
    QgsAttributeEditorField,
    QgsAttributeEditorRelation,
    QgsEditorWidgetSetup,
    QgsExpression,
    QgsMapLayerType,
    QgsMessageLog,
    QgsProcessingAlgorithm,
    QgsProcessingContext,
    QgsProcessingException,
    QgsProcessingLayerPostProcessorInterface,
    QgsProcessingOutputVectorLayer,
    QgsProcessingParameterEnum,
    QgsProcessingParameterString,
    QgsProject,
    QgsOptionalExpression,
    QgsRelation,
)


# Keep these Python objects alive until QGIS has called them.
# Hold post-processors until QGIS has loaded and handed over the output layer.
_POST_PROCESSORS = []
# Hold deferred configurators across Qt event-loop callbacks.
_DELAYED_CONFIGURATORS = []
LOG_TAG = "SoilWise SDO Geometry Tool"


# Applies all relation-dependent project configuration after provider loading.
class DelayedLayerConfigurator:
    """Completes relation, widget, form and layer-tree configuration."""

    def __init__(self, layer, parent_layer, project, table_name, relation_id):
        self.layer = layer
        self.parent_layer = parent_layer
        self.project = project
        self.table_name = table_name
        self.relation_id = relation_id

    @classmethod
    def _find_container(cls, element, wanted_name):
        """Recursively finds a named container in a drag-and-drop form."""
        if isinstance(element, QgsAttributeEditorContainer):
            if element.name().strip().casefold() == wanted_name.strip().casefold():
                return element

        if hasattr(element, "children"):
            for child in element.children():
                found = cls._find_container(child, wanted_name)
                if found is not None:
                    return found
        return None

    def _apply_child_form_stretches(self):
        """Reapplies stretch values to the live form tree and verifies them."""
        form = self.layer.editFormConfig()
        root = form.invisibleRootContainer()
        id_container = self._find_container(root, "ID")
        sdo_container = self._find_container(root, "Soil Derived Object")

        if id_container is None or sdo_container is None:
            self._log(
                "Unable to apply vertical stretch: form containers not found.",
                Qgis.Warning,
            )
            return

        id_container.setVerticalStretch(1)
        sdo_container.setVerticalStretch(10)
        self.layer.setEditFormConfig(form)

        # Read back from the form configuration actually stored on the layer.
        stored_form = self.layer.editFormConfig()
        stored_root = stored_form.invisibleRootContainer()
        stored_id = self._find_container(stored_root, "ID")
        stored_sdo = self._find_container(stored_root, "Soil Derived Object")
        self._log(
            "Stored vertical stretch values - ID: {}; Soil Derived Object: {}".format(
                stored_id.verticalStretch() if stored_id is not None else "NOT FOUND",
                stored_sdo.verticalStretch() if stored_sdo is not None else "NOT FOUND",
            ),
            Qgis.Info,
        )

    @classmethod
    def _form_contains_relation(cls, element, relation_id):
        """Checks whether a form already contains a relation editor."""
        if isinstance(element, QgsAttributeEditorRelation):
            try:
                if element.relation().id() == relation_id:
                    return True
            except Exception:
                try:
                    if element.name() == relation_id:
                        return True
                except Exception:
                    pass

        if hasattr(element, "children"):
            for child in element.children():
                if cls._form_contains_relation(child, relation_id):
                    return True
        return False

    def _log(self, message, level=Qgis.Info):
        """Writes a message to the QGIS Log Messages panel."""
        QgsMessageLog.logMessage(message, LOG_TAG, level)

    # First deferred pass: reload the provider, rebuild relations and forms.
    def apply(self):
        """
        First deferred stage.

        Reopens the child provider, recreates the relation, builds both forms,
        temporarily resets the foreign-key widget to Text Edit, and schedules the
        final Relation Reference setup for the following Qt event-loop cycle.
        """
        try:
            if self.layer is None or not self.layer.isValid():
                self._log(
                    "Delayed configuration failed: the output layer is invalid.",
                    Qgis.Critical,
                )
                self._release_reference()
                return

            relation_manager = self.project.relationManager()

            # ----------------------------------------------------------
            # 1. Reopen the child provider on the SAME layer object
            # ----------------------------------------------------------
            source = self.layer.source()
            layer_name = self.layer.name()
            provider_key = self.layer.providerType()

            self.layer.setDataSource(source, layer_name, provider_key)
            self.layer.updateFields()

            provider = self.layer.dataProvider()
            if provider is not None and hasattr(provider, "reloadData"):
                provider.reloadData()

            self.layer.updateFields()

            # ----------------------------------------------------------
            # 2. Recreate the relation AFTER setDataSource()
            # ----------------------------------------------------------
            previous_relation = relation_manager.relation(self.relation_id)
            if previous_relation.isValid():
                relation_manager.removeRelation(self.relation_id)

            refreshed_relation = QgsRelation()
            refreshed_relation.setId(self.relation_id)
            refreshed_relation.setName(
                "{} - SoilDerivedObject".format(self.table_name)
            )
            refreshed_relation.setReferencedLayer(self.parent_layer.id())
            refreshed_relation.setReferencingLayer(self.layer.id())
            refreshed_relation.addFieldPair("guid_soilderivedobject", "guid")

            if not refreshed_relation.isValid():
                self._log(
                    "Delayed configuration failed: the relation could not be "
                    "recreated after reloading the child layer.",
                    Qgis.Critical,
                )
                self._release_reference()
                return

            relation_manager.addRelation(refreshed_relation)
            relation_manager.updateRelationsStatus()

            registered_relation = relation_manager.relation(self.relation_id)
            if not registered_relation.isValid():
                self._log(
                    "Delayed configuration failed: the recreated relation is "
                    "invalid in the project relation manager.",
                    Qgis.Critical,
                )
                self._release_reference()
                return

            # ----------------------------------------------------------
            # 3. Resolve fields from the reconstructed child layer
            # ----------------------------------------------------------
            fk_index = self.layer.fields().indexOf("guid_soilderivedobject")
            id_index = self.layer.fields().indexOf("id")
            guid_index = self.layer.fields().indexOf("guid")

            if min(fk_index, id_index, guid_index) < 0:
                self._log(
                    "Delayed configuration failed: required fields were not found.",
                    Qgis.Critical,
                )
                self._release_reference()
                return

            # Configuration to be applied during the SECOND deferred stage.
            # Definitive Relation Reference settings for the foreign-key field.
            widget_config = {
                "Relation": registered_relation.id(),
                "ReferencedLayerId": self.parent_layer.id(),
                "ReferencedLayerName": self.parent_layer.name(),
                "ReferencedLayerDataSource": self.parent_layer.source(),
                "ReferencedLayerProviderKey": self.parent_layer.providerType(),
                "AllowNULL": False,
                "ReadOnly": False,
                "OrderByValue": False,
                "OrderExpression": "",
                "MapIdentification": False,
                "AllowAddFeatures": False,
                "ShowForm": False,
                "ShowOpenFormButton": True,
                "FilterFields": [],
                "FilterExpression": "",
                "ChainFilters": False,
                "FetchLimitActive": False,
                "FetchLimitNumber": 0,
            }

            # ----------------------------------------------------------
            # 4. Configure alias and feature preview
            # ----------------------------------------------------------
            self.layer.setFieldAlias(fk_index, "Soil Derived Object")

            # Human-readable feature label resolved from the related parent table.
            preview_expression = """COALESCE(attribute(get_feature
(
    'soilderivedobject',
    'guid',
    "guid_soilderivedobject"
)
,'inspireid_localid'
)
)"""
            self.layer.setDisplayExpression(preview_expression)

            # ----------------------------------------------------------
            # 5. Build the custom child-layer form
            # ----------------------------------------------------------
            # Replace the generated form with a controlled Drag and Drop layout.
            child_form = self.layer.editFormConfig()
            child_form.setLayout(Qgis.AttributeFormLayout.DragAndDrop)
            child_form.clearTabs()
            child_root = child_form.invisibleRootContainer()

            id_group = QgsAttributeEditorContainer("ID", child_root)
            id_group.setIsGroupBox(True)
            id_group.setCollapsed(True)
            id_group.setColumnCount(1)
            id_group.setVerticalStretch(1)
            id_group.setVisibilityExpression(
                QgsOptionalExpression(
                    QgsExpression("@qgis_platform = 'desktop'"),
                    True,
                )
            )
            id_group.addChildElement(
                QgsAttributeEditorField("id", id_index, id_group)
            )
            id_group.addChildElement(
                QgsAttributeEditorField("guid", guid_index, id_group)
            )
            child_root.addChildElement(id_group)
            sdo_row = QgsAttributeEditorContainer(
                "Soil Derived Object", child_root
            )
            sdo_row.setType(Qgis.AttributeEditorContainerType.Row)
            sdo_row.setVerticalStretch(10)
            sdo_row.addChildElement(
                QgsAttributeEditorField(
                    "guid_soilderivedobject", fk_index, sdo_row
                )
            )
            child_root.addChildElement(sdo_row)
            self.layer.setEditFormConfig(child_form)

            # ----------------------------------------------------------
            # 6. Add the child subform to the parent soilderivedobject form
            # ----------------------------------------------------------
            # Expose this child relation inside the parent GEOMETRY section.
            parent_form = self.parent_layer.editFormConfig()
            parent_root = parent_form.invisibleRootContainer()

            if parent_root is not None and not self._form_contains_relation(
                parent_root, self.relation_id
            ):
                geometry_container = self._find_container(
                    parent_root, "GEOMETRY"
                )
                destination = (
                    geometry_container
                    if geometry_container is not None
                    else parent_root
                )

                relation_element = QgsAttributeEditorRelation(
                    registered_relation, destination
                )
                relation_element.setLabel(self.table_name)
                destination.addChildElement(relation_element)
                self.parent_layer.setEditFormConfig(parent_form)

            # ----------------------------------------------------------
            # 7. Temporarily reset the widget factory to Text Edit
            # ----------------------------------------------------------
            # This discards the Relation Reference wrapper/cache which QGIS may
            # have created while the empty child layer was still initializing.
            self.layer.setEditorWidgetSetup(
                fk_index,
                QgsEditorWidgetSetup("TextEdit", {}),
            )

            relation_manager.updateRelationsStatus()
            self.layer.updatedFields.emit()
            self.layer.emitStyleChanged()
            self.layer.triggerRepaint()

            self._log(
                "The temporary Text Edit reset was applied. The final Relation "
                "Reference setup is scheduled for the next event-loop cycle."
            )

            # Keep this object alive and apply Relation Reference only after Qt
            # has processed the temporary Text Edit configuration.
            QTimer.singleShot(
                0,
                lambda: self._apply_relation_reference(
                    fk_index,
                    widget_config,
                ),
            )

        except Exception as exc:
            self._log(
                "First-stage delayed configuration error: {}".format(exc),
                Qgis.Critical,
            )
            self._release_reference()

    # Second deferred pass: install the final relation-aware editor widget.
    def _apply_relation_reference(self, fk_index, widget_config):
        """Second deferred stage: applies the definitive Relation Reference."""
        try:
            relation_manager = self.project.relationManager()
            relation_manager.updateRelationsStatus()

            registered_relation = relation_manager.relation(self.relation_id)
            if not registered_relation.isValid():
                self._log(
                    "Final widget initialization failed: the relation is invalid.",
                    Qgis.Critical,
                )
                return

            # Ensure that the config uses the definitive relation from the manager.
            widget_config["Relation"] = registered_relation.id()

            self.layer.setEditorWidgetSetup(
                fk_index,
                QgsEditorWidgetSetup("RelationReference", widget_config),
            )
            self.layer.setFieldAlias(fk_index, "Soil Derived Object")

            # Force field/form consumers to rebuild the editor widget.
            self.layer.updatedFields.emit()
            self.layer.emitStyleChanged()
            self.layer.triggerRepaint()
            relation_manager.updateRelationsStatus()

            self.parent_layer.updatedFields.emit()
            self.parent_layer.emitStyleChanged()
            self.parent_layer.triggerRepaint()
            # Widget initialization can rebuild the form configuration. Reapply
            # the stretch factors to the final live tree before project saving.
            self._apply_child_form_stretches()
            self.project.setDirty(True)

            if self.project.fileName():
                if not self.project.write():
                    self._log(
                        "The Relation Reference widget was configured, but the "
                        "project could not be saved.",
                        Qgis.Warning,
                    )
            else:
                self._log(
                    "The configuration was applied, but the project has no file "
                    "path. Save it manually before closing QGIS.",
                    Qgis.Warning,
                )

            applied_setup = self.layer.editorWidgetSetup(fk_index)
            self._log(
                "Relation Reference initialization completed. Widget: {}; "
                "relation: {}".format(
                    applied_setup.type(),
                    applied_setup.config().get("Relation", "NOT SET"),
                ),
                Qgis.Info,
            )

        except Exception as exc:
            self._log(
                "Final Relation Reference initialization error: {}".format(exc),
                Qgis.Critical,
            )
        finally:
            self._release_reference()

    def _release_reference(self):
        """Releases the protective global reference after all callbacks finish."""
        try:
            _DELAYED_CONFIGURATORS.remove(self)
        except ValueError:
            pass


# Receives the newly loaded layer and starts deferred project configuration.
class SDOGeometryPostProcessor(QgsProcessingLayerPostProcessorInterface):
    """Registers a provisional relation and schedules delayed configuration."""

    def __init__(self, table_name, relation_id, relation_name):
        super().__init__()
        self.table_name = table_name
        self.relation_id = relation_id
        self.relation_name = relation_name

    @staticmethod
    # Resolve the actual table name, falling back to the visible layer name.
    def _source_table_name(layer):
        for part in layer.source().split("|")[1:]:
            if part.lower().startswith("layername="):
                return part.split("=", 1)[1]
        return layer.name()

    @classmethod
    # Locate the required parent layer by visible name or source table name.
    def _find_soilderivedobject_layer(cls, project):
        for candidate in project.mapLayers().values():
            if candidate.type() != QgsMapLayerType.VectorLayer:
                continue
            if (
                candidate.name().strip().casefold() == "soilderivedobject"
                or cls._source_table_name(candidate).strip().casefold()
                == "soilderivedobject"
            ):
                return candidate
        return None

    # QGIS calls this method after the output layer has been loaded.
    def postProcessLayer(self, layer, context, feedback):
        if layer is None or not layer.isValid():
            if feedback:
                feedback.reportError(
                    "Post-processing failed: the output layer is invalid."
                )
            return

        project = context.project() or QgsProject.instance()
        parent_layer = self._find_soilderivedobject_layer(project)

        if parent_layer is None or parent_layer.fields().indexOf("guid") < 0:
            if feedback:
                feedback.reportError(
                    "Post-processing failed: soilderivedobject or soilderivedobject.guid is missing."
                )
            return

        relation_manager = project.relationManager()
        previous = relation_manager.relation(self.relation_id)
        if previous.isValid():
            relation_manager.removeRelation(self.relation_id)

        provisional_relation = QgsRelation()
        provisional_relation.setId(self.relation_id)
        provisional_relation.setName(self.relation_name)
        provisional_relation.setReferencedLayer(parent_layer.id())
        provisional_relation.setReferencingLayer(layer.id())
        provisional_relation.addFieldPair("guid_soilderivedobject", "guid")

        if not provisional_relation.isValid():
            if feedback:
                feedback.reportError(
                    "Post-processing failed: provisional QGIS relation is invalid."
                )
            return

        relation_manager.addRelation(provisional_relation)
        relation_manager.updateRelationsStatus()
        project.setDirty(True)

        if feedback:
            feedback.pushInfo(
                "The output layer was loaded. The two-stage Relation Reference "
                "initialization is scheduled now."
            )

        configurator = DelayedLayerConfigurator(
            layer,
            parent_layer,
            project,
            self.table_name,
            self.relation_id,
        )
        _DELAYED_CONFIGURATORS.append(configurator)
        QTimer.singleShot(0, configurator.apply)


# Main Processing algorithm exposed in the QGIS Toolbox.
class CreateSDOGeometryLayer(QgsProcessingAlgorithm):
    """Creates the GeoPackage table and schedules QGIS layer configuration."""

    # Stable identifiers used by QGIS Processing for parameters and output.
    TABLE_NAME = "TABLE_NAME"
    GEOMETRY_TYPE = "GEOMETRY_TYPE"
    OUTPUT = "OUTPUT"

    WRONG_PROJECT_MESSAGE = (
        "Unable to run the script.\n"
        "This script is designed to work exclusively with the QGIS project "
        "associated with the SoilWise GeoPackage. Please ensure that the "
        "correct project is open in QGIS, then run the process again."
    )

    def tr(self, text):
        return QCoreApplication.translate(
            "CreateSDOGeometryLayer", text
        )

    def createInstance(self):
        return CreateSDOGeometryLayer()

    def name(self):
        # Unique ID to avoid conflicts with older versions during testing.
        return "create_sdo_geometry_layer"

    def displayName(self):
        return self.tr("Create SDO Geometry Layer")

    def group(self):
        return self.tr("SoilWise Geopackage Tools")

    def groupId(self):
        return "soilwise_gpkg_tools"

    def shortHelpString(self):
        """Returns the concise HTML help displayed by QGIS Processing."""
        return self.tr(
            "<h3>Create SDO Geometry Layer</h3>"
            "<p>Creates a new geometry layer in the GeoPackage used by the "
            "<code>soilderivedobject</code> layer currently loaded in the QGIS "
            "project. The new layer is linked to SoilDerivedObject through "
            "<code>guid_soilderivedobject</code> → <code>guid</code>.</p>"
            "<h4>Inputs</h4>"
            "<ul>"
            "<li><b>New SDO geometry table name</b>: a new table name containing "
            "only letters, digits and underscores; the first character must be a "
            "letter or underscore.</li>"
            "<li><b>Geometry type</b>: Point, MultiPoint, LineString, "
            "MultiLineString, Polygon or MultiPolygon.</li>"
            "</ul>"
            "<h4>GeoPackage configuration</h4>"
            "<p>The tool creates the spatial table in <b>EPSG:3035</b>, registers "
            "it in <code>gpkg_contents</code> and "
            "<code>gpkg_geometry_columns</code>, creates the geometry index and "
            "adds GUID-management triggers. The foreign key to "
            "<code>soilderivedobject.guid</code> uses cascading update and "
            "delete rules.</p>"
            "<h4>QGIS project configuration</h4>"
            "<p>After loading the new layer, the tool creates the QGIS relation, "
            "places the layer in the <b>Soil Derived Object</b> group and builds a "
            "Drag and Drop attribute form. The "
            "<code>guid_soilderivedobject</code> field uses a Relation Reference "
            "widget with <b>Show Open Form Button</b> enabled. The child relation "
            "is also added to the <b>GEOMETRY</b> section of the parent form.</p>"
            "<p>The layer display expression retrieves "
            "<code>inspireid_localid</code> from the related SoilDerivedObject, so "
            "feature lists and the form side panel show a readable identifier.</p>"
            "<h4>Requirements</h4>"
            "<p>The active project must contain a valid "
            "<code>soilderivedobject</code> vector layer with a "
            "<code>guid</code> field. Save the QGIS project after execution to "
            "preserve the relation, widget and form configuration. If the widget "
            "does not refresh immediately, save and reopen the project.</p>"
        )

    # Declare the table-name input, geometry drop-down and vector output.
    def initAlgorithm(self, config=None):
        self.addParameter(
            QgsProcessingParameterString(
                self.TABLE_NAME,
                self.tr("New SDO geometry table name"),
                defaultValue="soilderivedobject_geometry",
            )
        )
        self.addParameter(
            QgsProcessingParameterEnum(
                self.GEOMETRY_TYPE,
                self.tr("Geometry type"),
                options=[
                    "Point",
                    "MultiPoint",
                    "LineString",
                    "MultiLineString",
                    "Polygon",
                    "MultiPolygon",
                ],
                defaultValue=0,
                allowMultiple=False,
            )
        )
        self.addOutput(
            QgsProcessingOutputVectorLayer(
                self.OUTPUT,
                self.tr("New SDO Geometry layer"),
            )
        )

    @staticmethod
    # Quote SQLite identifiers safely before interpolating table/object names.
    def _quote_identifier(identifier):
        return '"' + identifier.replace('"', '""') + '"'

    @staticmethod
    # Extract the physical GeoPackage path from a QGIS OGR layer URI.
    def _gpkg_path_from_layer(layer):
        return os.path.abspath(layer.source().split("|", 1)[0])

    @staticmethod
    def _source_table_name(layer):
        for part in layer.source().split("|")[1:]:
            if part.lower().startswith("layername="):
                return part.split("=", 1)[1]
        return layer.name()

    @classmethod
    def _find_soilderivedobject_layer(cls, project):
        for candidate in project.mapLayers().values():
            if candidate.type() != QgsMapLayerType.VectorLayer:
                continue
            if (
                candidate.name().strip().casefold() == "soilderivedobject"
                or cls._source_table_name(candidate).strip().casefold()
                == "soilderivedobject"
            ):
                return candidate
        return None

    # Validate the project, create the GeoPackage table and schedule setup.
    def processAlgorithm(self, parameters, context, feedback):
        project = context.project() or QgsProject.instance()

        feedback.pushInfo("1/5 - Checking the SoilWise project...")
        feedback.setProgress(5)

        parent_layer = self._find_soilderivedobject_layer(project)
        if parent_layer is None or parent_layer.fields().indexOf("guid") < 0:
            raise QgsProcessingException(self.WRONG_PROJECT_MESSAGE)

        gpkg_path = self._gpkg_path_from_layer(parent_layer)
        if not gpkg_path.lower().endswith(".gpkg") or not os.path.isfile(
            gpkg_path
        ):
            raise QgsProcessingException(self.WRONG_PROJECT_MESSAGE)

        table_name = self.parameterAsString(
            parameters, self.TABLE_NAME, context
        ).strip()

        if not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", table_name):
            raise QgsProcessingException(
                "Invalid table name. Use letters, digits and underscores only; "
                "the first character must be a letter or underscore."
            )
        geometry_index = self.parameterAsEnum(
            parameters, self.GEOMETRY_TYPE, context
        )
        # Values written to gpkg_geometry_columns and the SQL column type.
        geometry_types = (
            "POINT",
            "MULTIPOINT",
            "LINESTRING",
            "MULTILINESTRING",
            "POLYGON",
            "MULTIPOLYGON",
        )
        if geometry_index < 0 or geometry_index >= len(geometry_types):
            raise QgsProcessingException("Invalid geometry type.")
        geometry_type = geometry_types[geometry_index]

        parent_table = self._source_table_name(parent_layer)
        relation_id = table_name + "_soilderivedobject_rel"
        relation_name = table_name + " - SoilDerivedObject"

        q_table = self._quote_identifier(table_name)
        q_index = self._quote_identifier(table_name + "_idx")
        q_insert_trigger = self._quote_identifier(
            table_name + "_geomguid"
        )
        q_update_trigger = self._quote_identifier(
            table_name + "_geomguidupdate"
        )
        q_parent_table = self._quote_identifier(parent_table)

        feedback.pushInfo("2/5 - Creating the GeoPackage table...")
        feedback.setProgress(20)

        # Create the child table and enforce the parent foreign-key relation.
        create_table_sql = f"""
            CREATE TABLE {q_table} (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                guid TEXT UNIQUE,
                geometry {geometry_type} NOT NULL,
                guid_soilderivedobject TEXT NOT NULL,
                FOREIGN KEY (guid_soilderivedobject)
                    REFERENCES {q_parent_table}(guid)
                    ON DELETE CASCADE
                    ON UPDATE CASCADE
            )
        """

        # Register the feature table in the standard GeoPackage catalogue.
        insert_contents_sql = """
            INSERT INTO gpkg_contents (
                table_name, data_type, identifier, description, last_change,
                min_x, min_y, max_x, max_y, srs_id
            ) VALUES (
                ?, 'features', ?, ?, strftime('%Y-%m-%dT%H:%M:%fZ','now'),
                NULL, NULL, NULL, NULL, 3035
            )
        """

        # Register geometry type, CRS and dimensionality metadata.
        insert_geometry_sql = """
            INSERT INTO gpkg_geometry_columns (
                table_name, column_name, geometry_type_name, srs_id, z, m
            ) VALUES (?, 'geometry', ?, 3035, 0, 0)
        """

        # Generate a UUID-like GUID when a new record has no GUID value.
        create_guid_trigger_sql = f"""
            CREATE TRIGGER {q_insert_trigger}
            AFTER INSERT ON {q_table}
            FOR EACH ROW
            WHEN NEW.guid IS NULL
            BEGIN
                UPDATE {q_table}
                SET guid = lower(
                    (SELECT hex(randomblob(4)) || '-' || hex(randomblob(2)) ||
                    '-' || '4' || substr(hex(randomblob(2)), 2) || '-' ||
                    substr('AB89', 1 + (abs(random()) % 4), 1) ||
                    substr(hex(randomblob(2)), 2) || '-' || hex(randomblob(6)))
                )
                WHERE rowid = NEW.rowid;
            END
        """

        # Prevent changes to an existing GUID after initial assignment.
        protect_guid_trigger_sql = f"""
            CREATE TRIGGER {q_update_trigger}
            AFTER UPDATE OF guid ON {q_table}
            FOR EACH ROW
            WHEN OLD.guid IS NOT NULL
             AND NEW.guid IS NOT OLD.guid
            BEGIN
                SELECT RAISE(ABORT, 'Cannot update guid column.');
            END
        """

        # Execute schema changes atomically; rollback leaves no partial table.
        connection = None
        try:
            connection = sqlite3.connect(gpkg_path)
            connection.execute("PRAGMA foreign_keys = ON")
            cursor = connection.cursor()

            if cursor.execute(
                "SELECT 1 FROM sqlite_master WHERE type='table' AND name=?",
                (table_name,),
            ).fetchone():
                raise QgsProcessingException(
                    "The table '{}' already exists.".format(table_name)
                )

            connection.execute("BEGIN")
            cursor.execute(create_table_sql)
            cursor.execute(
                insert_contents_sql,
                (table_name, table_name, table_name + " Table"),
            )
            cursor.execute(
                f"CREATE INDEX {q_index} ON {q_table}(geometry)"
            )
            cursor.execute(insert_geometry_sql, (table_name, geometry_type))
            cursor.execute(create_guid_trigger_sql)
            cursor.execute(protect_guid_trigger_sql)
            connection.commit()

        except QgsProcessingException:
            if connection is not None:
                connection.rollback()
            raise
        except sqlite3.Error as exc:
            if connection is not None:
                connection.rollback()
            raise QgsProcessingException(
                "SQLite error. No changes were committed: {}".format(exc)
            )
        finally:
            if connection is not None:
                connection.close()

        feedback.pushInfo("3/5 - Table, index and triggers created.")
        feedback.setProgress(60)

        # Ask Processing to load the new table as an OGR vector layer.
        layer_uri = "{}|layername={}".format(gpkg_path, table_name)

        post_processor = SDOGeometryPostProcessor(
            table_name,
            relation_id,
            relation_name,
        )
        _POST_PROCESSORS.append(post_processor)

        feedback.pushInfo("4/5 - Registering the output post-processor...")
        feedback.setProgress(78)

        # Place the layer in the dedicated project group and attach post-processing.
        details = QgsProcessingContext.LayerDetails(
            table_name,
            project,
            self.OUTPUT,
        )
        details.groupName = "Soil Derived Object"
        details.forceName = True
        details.setPostProcessor(post_processor)
        context.addLayerToLoadOnCompletion(layer_uri, details)

        feedback.pushInfo(
            "5/5 - The layer will be loaded and configured after Processing "
            "finishes."
        )
        feedback.setProgress(100)

        return {self.OUTPUT: layer_uri}
