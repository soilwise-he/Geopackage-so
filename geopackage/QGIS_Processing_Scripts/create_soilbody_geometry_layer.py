# -*- coding: utf-8 -*-
"""
QGIS Processing tool for creating a SoilBody geometry child layer.

The algorithm creates a new MULTIPOLYGON feature table in the GeoPackage used
by the ``soilbody`` layer currently loaded in the QGIS project. The new table is
registered in the standard GeoPackage catalog with EPSG:3035 and contains a
foreign key from ``guid_soilbody`` to ``soilbody.guid``.

After Processing creates and loads the table, a post-processor registers the
QGIS parent-child relation. Two deferred Qt callbacks then rebuild the child
provider and apply the final Relation Reference widget. This staged approach is
required because relation-aware editor widgets are not always initialized
correctly while a newly created provider is still being loaded.

The completed project configuration includes a Drag and Drop child form, an
Open Form button in the ``guid_soilbody`` Relation Reference widget, a readable
feature display expression and a child relation editor in the GEOMETRY section
of the parent SoilBody form. Project-level settings are saved when the QGIS
project already has a valid file path.
"""

# Standard-library modules used for path handling, validation and SQLite DDL.
import os
import re
import sqlite3

# QTimer defers relation-dependent setup until QGIS finishes loading the layer.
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
    QgsProcessingParameterString,
    QgsProject,
    QgsOptionalExpression,
    QgsRelation,
)


# Keep these Python objects alive until QGIS has called them.
# Keep post-processors alive until QGIS invokes postProcessLayer().
_POST_PROCESSORS = []
# Keep deferred configurators alive across Qt event-loop callbacks.
_DELAYED_CONFIGURATORS = []
LOG_TAG = "SoilWise Geometry Tool"


# Completes project-level relation, widget, form and layer-tree configuration.
class DelayedLayerConfigurator:
    """Completes relation, widget, form and layer-tree configuration."""

    # Store the loaded child, its parent and stable relation identifiers.
    def __init__(self, layer, parent_layer, project, table_name, relation_id):
        self.layer = layer
        self.parent_layer = parent_layer
        self.project = project
        self.table_name = table_name
        self.relation_id = relation_id

    @classmethod
    # Traverse a Drag and Drop form tree and return a named container.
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
        soilbody_container = self._find_container(root, "Soil Body")

        if id_container is None or soilbody_container is None:
            self._log(
                "Unable to apply vertical stretch: form containers not found.",
                Qgis.Warning,
            )
            return

        id_container.setVerticalStretch(1)
        soilbody_container.setVerticalStretch(10)
        self.layer.setEditFormConfig(form)

        stored_form = self.layer.editFormConfig()
        stored_root = stored_form.invisibleRootContainer()
        stored_id = self._find_container(stored_root, "ID")
        stored_soilbody = self._find_container(stored_root, "Soil Body")
        self._log(
            "Stored vertical stretch values - ID: {}; Soil Body: {}".format(
                stored_id.verticalStretch() if stored_id is not None else "NOT FOUND",
                stored_soilbody.verticalStretch()
                if stored_soilbody is not None
                else "NOT FOUND",
            ),
            Qgis.Info,
        )

    @classmethod
    # Prevent the same relation editor from being inserted more than once.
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

    # Centralize messages in the QGIS Log Messages panel.
    def _log(self, message, level=Qgis.Info):
        """Writes a message to the QGIS Log Messages panel."""
        QgsMessageLog.logMessage(message, LOG_TAG, level)

    # First deferred stage: rebuild the provider, relation and both forms.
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
                "{} - SoilBody".format(self.table_name)
            )
            refreshed_relation.setReferencedLayer(self.parent_layer.id())
            refreshed_relation.setReferencingLayer(self.layer.id())
            refreshed_relation.addFieldPair("guid_soilbody", "guid")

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
            fk_index = self.layer.fields().indexOf("guid_soilbody")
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
            # Final Relation Reference options applied in the second deferred stage.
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
            # Present a readable alias instead of the physical foreign-key name.
            self.layer.setFieldAlias(fk_index, "Soil Body")

            # Resolve the parent inspireid_localid for feature lists and side panels.
            preview_expression = """COALESCE(attribute(get_feature
(
    'soilbody',
    'guid',
    \"guid_soilbody\"
)
,'inspireid_localid'
)
)"""
            self.layer.setDisplayExpression(preview_expression)

            # ----------------------------------------------------------
            # 5. Build the custom child-layer form
            # ----------------------------------------------------------
            # Replace the default generated form with a controlled Drag and Drop form.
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
            soilbody_row = QgsAttributeEditorContainer(
                "Soil Body", child_root
            )
            soilbody_row.setType(Qgis.AttributeEditorContainerType.Row)
            soilbody_row.setVerticalStretch(10)
            soilbody_row.addChildElement(
                QgsAttributeEditorField(
                    "guid_soilbody", fk_index, soilbody_row
                )
            )
            child_root.addChildElement(soilbody_row)
            self.layer.setEditFormConfig(child_form)

            # ----------------------------------------------------------
            # 6. Add the child subform to the parent soilbody form
            # ----------------------------------------------------------
            # Add the child relation editor to the parent GEOMETRY section.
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

    # Second deferred stage: install the definitive relation-aware widget.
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
            self.layer.setFieldAlias(fk_index, "Soil Body")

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

    # Release the protective global reference after all callbacks complete.
    def _release_reference(self):
        """Releases the protective global reference after all callbacks finish."""
        try:
            _DELAYED_CONFIGURATORS.remove(self)
        except ValueError:
            pass


# QGIS invokes this post-processor after loading the output vector layer.
class SoilBodyGeometryPostProcessor(QgsProcessingLayerPostProcessorInterface):
    """Registers a provisional relation and schedules delayed configuration."""

    # Preserve names needed to create the provisional project relation.
    def __init__(self, table_name, relation_id, relation_name):
        super().__init__()
        self.table_name = table_name
        self.relation_id = relation_id
        self.relation_name = relation_name

    @staticmethod
    # Extract layername= from an OGR URI, falling back to the visible name.
    def _source_table_name(layer):
        for part in layer.source().split("|")[1:]:
            if part.lower().startswith("layername="):
                return part.split("=", 1)[1]
        return layer.name()

    @classmethod
    # Find the required SoilBody parent by display name or physical table name.
    def _find_soilbody_layer(cls, project):
        for candidate in project.mapLayers().values():
            if candidate.type() != QgsMapLayerType.VectorLayer:
                continue
            if (
                candidate.name().strip().casefold() == "soilbody"
                or cls._source_table_name(candidate).strip().casefold()
                == "soilbody"
            ):
                return candidate
        return None

    # Register a provisional relation before scheduling full deferred setup.
    def postProcessLayer(self, layer, context, feedback):
        if layer is None or not layer.isValid():
            if feedback:
                feedback.reportError(
                    "Post-processing failed: the output layer is invalid."
                )
            return

        project = context.project() or QgsProject.instance()
        # The loaded SoilBody layer determines both the target file and parent table.
        parent_layer = self._find_soilbody_layer(project)

        if parent_layer is None or parent_layer.fields().indexOf("guid") < 0:
            if feedback:
                feedback.reportError(
                    "Post-processing failed: soilbody or soilbody.guid is missing."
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
        provisional_relation.addFieldPair("guid_soilbody", "guid")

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
class CreateSoilBodyGeometryTable(QgsProcessingAlgorithm):
    """Creates the GeoPackage table and schedules QGIS layer configuration."""

    # Stable parameter and output identifiers used by Processing models/history.
    TABLE_NAME = "TABLE_NAME"
    OUTPUT = "OUTPUT"

    WRONG_PROJECT_MESSAGE = (
        "Unable to run the script.\n"
        "This script is designed to work exclusively with the QGIS project "
        "associated with the SoilWise GeoPackage. Please ensure that the "
        "correct project is open in QGIS, then run the process again."
    )

    # Route user-facing strings through the QGIS translation framework.
    def tr(self, text):
        return QCoreApplication.translate(
            "CreateSoilBodyGeometryTable", text
        )

    # QGIS calls this factory when registering or cloning the algorithm.
    def createInstance(self):
        return CreateSoilBodyGeometryTable()

    # Return the internal, language-independent algorithm identifier.
    def name(self):
        # Unique ID to avoid conflicts with older versions during testing.
        return "create_soilbody_geometry_table_relation_reference_reset_no_reorder"

    # Return the label shown to users in the Processing Toolbox.
    def displayName(self):
        return self.tr("Create SoilBody Geometry Layer ")

    # Place this tool beside the other SoilWise GeoPackage scripts.
    def group(self):
        return self.tr("SoilWise Geopackage Tools")

    # Shared stable identifier used to merge tools into one Toolbox group.
    def groupId(self):
        return "soilwise_gpkg_tools"

    # Return the HTML help rendered in the Processing algorithm dialog.
    def shortHelpString(self):
        return self.tr(
            "<h3>Create a geometry layer linked to SoilBody</h3>"

            "<p>This tool creates a new <b>MULTIPOLYGON</b> feature table in "
            "the SoilWise GeoPackage and links it to the existing "
            "<b>soilbody</b> layer through the fields "
            "<code>guid_soilbody</code> and <code>guid</code>.</p>"

            "<p>The tool automatically:</p>"

            "<ul>"
            "<li>creates and registers the new table in the GeoPackage;</li>"
            "<li>creates the geometry index and GUID management triggers;</li>"
            "<li>loads the new layer into the <b>Soil Body</b> group, when the "
            "group is available;</li>"
            "<li>creates the QGIS parent-child relation;</li>"
            "<li>configures a genuine <b>Relation Reference</b> widget for "
            "selecting the related SoilBody;</li>"
            "<li>creates a custom child form with a collapsed <b>ID</b> group;</li>"
            "<li>adds the child subform to the <b>GEOMETRY</b> section of the "
            "soilbody form;</li>"
            "<li>sets the child-layer feature preview expression;</li>"
            "<li>and attempts to save the current QGIS project.</li>"
            "</ul>"

            "<p><b>Important:</b> the QGIS project must already have a valid "
            "file path and must be saved successfully before QGIS is closed. "
            "The new layer, relation, widget settings and customized forms are "
            "project-level configurations. If the project is not saved, these "
            "changes will not be preserved at the next startup. The new "
            "GeoPackage table will still exist, but it will need to be loaded "
            "manually and its relation, widget and forms will need to be "
            "configured again.</p>"

            "<p><b>Important:</b> if you experience any issues when editing the "
            "newly created layer, save the QGIS project, close QGIS, and restart "
            "the application before trying again.</p>"

            "<p><b>Project requirement:</b> this tool is designed exclusively "
            "for the QGIS project associated with the SoilWise GeoPackage. The "
            "project must contain a valid <b>soilbody</b> layer with a "
            "<code>guid</code> field.</p>"
        )

    # Declare the new table name and the output layer loaded on completion.
    def initAlgorithm(self, config=None):
        self.addParameter(
            QgsProcessingParameterString(
                self.TABLE_NAME,
                self.tr("New geometry name"),
                defaultValue="soilbody_newname",
            )
        )
        self.addOutput(
            QgsProcessingOutputVectorLayer(
                self.OUTPUT,
                self.tr("New SoilBody geometry layer"),
            )
        )

    @staticmethod
    # Quote SQLite object names safely; SQL identifiers cannot use placeholders.
    def _quote_identifier(identifier):
        return '"' + identifier.replace('"', '""') + '"'

    @staticmethod
    # Resolve the physical GeoPackage file from the parent layer URI.
    def _gpkg_path_from_layer(layer):
        return os.path.abspath(layer.source().split("|", 1)[0])

    @staticmethod
    def _source_table_name(layer):
        for part in layer.source().split("|")[1:]:
            if part.lower().startswith("layername="):
                return part.split("=", 1)[1]
        return layer.name()

    @classmethod
    def _find_soilbody_layer(cls, project):
        for candidate in project.mapLayers().values():
            if candidate.type() != QgsMapLayerType.VectorLayer:
                continue
            if (
                candidate.name().strip().casefold() == "soilbody"
                or cls._source_table_name(candidate).strip().casefold()
                == "soilbody"
            ):
                return candidate
        return None

    # Validate the active project, create the table and schedule QGIS setup.
    def processAlgorithm(self, parameters, context, feedback):
        project = context.project() or QgsProject.instance()

        feedback.pushInfo("1/5 - Checking the SoilWise project...")
        feedback.setProgress(5)

        parent_layer = self._find_soilbody_layer(project)
        if parent_layer is None or parent_layer.fields().indexOf("guid") < 0:
            raise QgsProcessingException(self.WRONG_PROJECT_MESSAGE)

        gpkg_path = self._gpkg_path_from_layer(parent_layer)
        if not gpkg_path.lower().endswith(".gpkg") or not os.path.isfile(
            gpkg_path
        ):
            raise QgsProcessingException(self.WRONG_PROJECT_MESSAGE)

        # Validate the requested name before interpolating it into SQLite DDL.
        table_name = self.parameterAsString(
            parameters, self.TABLE_NAME, context
        ).strip()

        if not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", table_name):
            raise QgsProcessingException(
                "Invalid table name. Use letters, digits and underscores only; "
                "the first character must be a letter or underscore."
            )

        parent_table = self._source_table_name(parent_layer)
        relation_id = table_name + "_soilbody_rel"
        relation_name = table_name + " - SoilBody"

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

        # Define the spatial child table and its mandatory parent foreign key.
        create_table_sql = f"""
            CREATE TABLE {q_table} (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                guid TEXT UNIQUE,
                geometry MULTIPOLYGON NOT NULL,
                guid_soilbody TEXT NOT NULL,
                FOREIGN KEY (guid_soilbody)
                    REFERENCES {q_parent_table}(guid)
            )
        """

        # Register the feature table in the standard GeoPackage catalog.
        insert_contents_sql = """
            INSERT INTO gpkg_contents (
                table_name, data_type, identifier, description, last_change,
                min_x, min_y, max_x, max_y, srs_id
            ) VALUES (
                ?, 'features', ?, ?, strftime('%Y-%m-%dT%H:%M:%fZ','now'),
                NULL, NULL, NULL, NULL, 3035
            )
        """

        # Register MULTIPOLYGON geometry metadata in EPSG:3035.
        insert_geometry_sql = """
            INSERT INTO gpkg_geometry_columns (
                table_name, column_name, geometry_type_name, srs_id, z, m
            ) VALUES (?, 'geometry', 'MULTIPOLYGON', 3035, 0, 0)
        """

        # Generate a UUID-like GUID when new features have no explicit GUID.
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

        # Prevent modification of a GUID after it has been assigned.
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

        # Execute all schema changes atomically and rollback on any failure.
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
            cursor.execute(insert_geometry_sql, (table_name,))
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

        # Build the OGR URI used by Processing to load the new table.
        layer_uri = "{}|layername={}".format(gpkg_path, table_name)

        # Attach project configuration to the output-layer loading lifecycle.
        post_processor = SoilBodyGeometryPostProcessor(
            table_name,
            relation_id,
            relation_name,
        )
        _POST_PROCESSORS.append(post_processor)

        feedback.pushInfo("4/5 - Registering the output post-processor...")
        feedback.setProgress(78)

        # Load the output in the Soil Body layer-tree group with its exact name.
        details = QgsProcessingContext.LayerDetails(
            table_name,
            project,
            self.OUTPUT,
        )
        details.groupName = "Soil Body"
        details.forceName = True
        details.setPostProcessor(post_processor)
        context.addLayerToLoadOnCompletion(layer_uri, details)

        feedback.pushInfo(
            "5/5 - The layer will be loaded and configured after Processing "
            "finishes."
        )
        feedback.setProgress(100)

        return {self.OUTPUT: layer_uri}
