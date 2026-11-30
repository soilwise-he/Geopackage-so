# -*- coding: utf-8 -*-
"""
Selective SoilDerivedObject export tool for the QGIS Processing Toolbox.

The selected geometry table is the only entry point for the export. Every
non-empty feature containing a valid ``guid_soilderivedobject`` identifies a
SoilDerivedObject to be transferred from the source GeoPackage to an existing
SoilWise target GeoPackage.

The algorithm copies, in dependency-safe order:
    1. the referenced ``soilderivedobject`` records;
    2. Datastreams whose ``guid_soilderivedobject`` refers to those records;
    3. Observations belonging to the selected Datastreams;
    4. available parent records required by Datastream foreign keys;
    5. valid rows from ``isbasedonobservedsoilprofile``, ``isbasedonsoilbody``
       and ``isbasedonsoilderivedobject``;
    6. the selected geometry layer, recreated in EPSG:3035 without a ``fid``
       attribute.

Optional relationship rows are copied only when their referenced records are
already available in the target. Derived Soil Profiles and
``derivedprofilepresenceinsoilbody`` are deliberately outside the workflow.
The target GeoPackage must already contain the non-spatial SoilWise schema.
"""

import os
import sqlite3

from qgis.PyQt.QtCore import QCoreApplication, QVariant
from qgis.core import (
    QgsCoordinateReferenceSystem,
    QgsCoordinateTransform,
    QgsFeature,
    QgsField,
    QgsFields,
    QgsProcessing,
    QgsProcessingAlgorithm,
    QgsProcessingException,
    QgsProcessingParameterEnum,
    QgsProcessingParameterFile,
    QgsProcessingParameterString,
    QgsProcessingOutputNumber,
    QgsVectorFileWriter,
    QgsVectorLayer,
    QgsWkbTypes,
)


# Main Processing algorithm exposed in the QGIS Toolbox.
class ExportSdoByGeometry(QgsProcessingAlgorithm):
    # Stable Processing parameter and output identifiers.
    SOURCE = 'SOURCE_GPKG'
    TARGET = 'TARGET_GPKG'
    GEOM_TABLE = 'GEOMETRY_TABLE'
    GEOM_TYPE = 'GEOMETRY_TYPE'
    OUT_SDO = 'COPIED_SDO'
    OUT_GEOM = 'COPIED_GEOMETRIES'
    OUT_DS = 'COPIED_DATASTREAMS'
    OUT_OBS = 'COPIED_OBSERVATIONS'
    OUT_REL = 'COPIED_RELATIONSHIPS'

    # User-facing values shown in the geometry-type drop-down.
    GEOMETRY_LABELS = [
        'Point', 'MultiPoint', 'LineString',
        'MultiLineString', 'Polygon', 'MultiPolygon'
    ]
    # QGIS WKB values aligned by index with GEOMETRY_LABELS.
    GEOMETRY_WKB = [
        QgsWkbTypes.Point, QgsWkbTypes.MultiPoint,
        QgsWkbTypes.LineString, QgsWkbTypes.MultiLineString,
        QgsWkbTypes.Polygon, QgsWkbTypes.MultiPolygon,
    ]

    def tr(self, text):
        return QCoreApplication.translate('ExportSdoByGeometry', text)

    def createInstance(self):
        return ExportSdoByGeometry()

    def name(self):
        return 'export_sdo_by_geometry'

    def displayName(self):
        return self.tr('Export SoilDerivedObject by geometry layer')

    def group(self):
        return self.tr('SoilWise Geopackage Tools')

    def groupId(self):
        return 'soilwise_gpkg_tools'

    def shortHelpString(self):
        """Returns the concise HTML help displayed by QGIS Processing."""
        return self.tr(
            "<h3>Export SoilDerivedObject by geometry layer</h3>"
            "<p>Exports a spatial subset of the SoilWise model using one geometry "
            "table as the only selection filter.</p>"
            "<h4>Required inputs</h4>"
            "<ul>"
            "<li><b>Source GeoPackage</b>: contains the geometry table and the "
            "related SoilWise records.</li>"
            "<li><b>Target GeoPackage</b>: must already contain the non-spatial "
            "SoilWise schema.</li>"
            "<li><b>Geometry table name</b>: source layer containing "
            "<code>guid_soilderivedobject</code>.</li>"
            "<li><b>Geometry type</b>: Point, MultiPoint, LineString, "
            "MultiLineString, Polygon or MultiPolygon. The selected type must "
            "match the source layer.</li>"
            "</ul>"
            "<h4>Exported content</h4>"
            "<p>For every non-empty geometry with a populated "
            "<code>guid_soilderivedobject</code>, the tool copies the related "
            "<code>soilderivedobject</code>, its Datastreams and their "
            "Observations. It also copies the foreign-key parent records required "
            "by the selected Datastreams.</p>"
            "<p>The optional tables <code>isbasedonobservedsoilprofile</code>, "
            "<code>isbasedonsoilbody</code> and "
            "<code>isbasedonsoilderivedobject</code> are copied only when their "
            "referenced records exist in the target, preventing broken foreign-key "
            "relationships.</p>"
            "<h4>Geometry output</h4>"
            "<p>The selected geometry layer is created or overwritten in the target "
            "with the same name and attribute structure, except for the "
            "<code>fid</code> field. Geometries are written in "
            "<b>ETRS89-extended / LAEA Europe (EPSG:3035)</b> and are transformed "
            "when the source CRS differs.</p>"
            "<p><b>Not included:</b> Derived Soil Profiles, Profile Elements, "
            "Samples, Sampling records and "
            "<code>derivedprofilepresenceinsoilbody</code>.</p>"
        )

    # Declare all inputs and numeric summary outputs shown by Processing.
    def initAlgorithm(self, config=None):
        self.addParameter(QgsProcessingParameterFile(
            self.SOURCE,
            self.tr('Source GeoPackage'),
            behavior=QgsProcessingParameterFile.File,
            fileFilter='GeoPackage (*.gpkg)'
        ))
        self.addParameter(QgsProcessingParameterFile(
            self.TARGET,
            self.tr('Target GeoPackage (existing SoilWise schema)'),
            behavior=QgsProcessingParameterFile.File,
            fileFilter='GeoPackage (*.gpkg)'
        ))
        self.addParameter(QgsProcessingParameterString(
            self.GEOM_TABLE,
            self.tr('Geometry table name'),
            defaultValue='soilderivedobject_geom'
        ))
        self.addParameter(QgsProcessingParameterEnum(
            self.GEOM_TYPE,
            self.tr('Geometry type'),
            options=self.GEOMETRY_LABELS,
            defaultValue=0,
            allowMultiple=False
        ))
        self.addOutput(QgsProcessingOutputNumber(self.OUT_SDO, self.tr('Copied SoilDerivedObjects')))
        self.addOutput(QgsProcessingOutputNumber(self.OUT_GEOM, self.tr('Copied geometries')))
        self.addOutput(QgsProcessingOutputNumber(self.OUT_DS, self.tr('Copied Datastreams')))
        self.addOutput(QgsProcessingOutputNumber(self.OUT_OBS, self.tr('Copied Observations')))
        self.addOutput(QgsProcessingOutputNumber(self.OUT_REL, self.tr('Copied relationships')))

    @staticmethod
    # Quote SQLite identifiers safely; table names cannot be SQL parameters.
    def _quote_identifier(name):
        if not name or '\x00' in name:
            raise QgsProcessingException('Invalid table name.')
        return '"' + name.replace('"', '""') + '"'

    @staticmethod
    # Check tables and views without raising an error for optional relations.
    def _table_exists(conn, table):
        return conn.execute(
            "SELECT 1 FROM sqlite_master WHERE type IN ('table','view') AND name=?",
            (table,)
        ).fetchone() is not None

    @staticmethod
    # Read the physical column order from SQLite metadata.
    def _columns(conn, table):
        q = 'PRAGMA table_info(' + ExportSdoByGeometry._quote_identifier(table) + ')'
        return [row[1] for row in conn.execute(q)]

    @staticmethod
    # Copy only columns shared by source and target, ignoring existing rows.
    def _copy_rows(source, target, table, where_sql='1=1', params=()):
        """Copies rows with matching columns. Returns inserted-row count."""
        if not ExportSdoByGeometry._table_exists(source, table):
            return 0
        if not ExportSdoByGeometry._table_exists(target, table):
            return 0

        src_cols = ExportSdoByGeometry._columns(source, table)
        tgt_cols = set(ExportSdoByGeometry._columns(target, table))
        cols = [c for c in src_cols if c in tgt_cols]
        if not cols:
            return 0

        qt = ExportSdoByGeometry._quote_identifier(table)
        qcols = ', '.join(ExportSdoByGeometry._quote_identifier(c) for c in cols)
        rows = [tuple(row) for row in source.execute(
            f'SELECT {qcols} FROM {qt} WHERE {where_sql}', params
        ).fetchall()]
        if not rows:
            return 0

        placeholders = ','.join('?' for _ in cols)
        before = target.total_changes
        target.executemany(
            f'INSERT OR IGNORE INTO {qt} ({qcols}) VALUES ({placeholders})', rows
        )
        return target.total_changes - before

    @staticmethod
    # Build a parameterized SQLite IN clause, including the empty-set case.
    def _in_clause(values):
        values = list(values)
        if not values:
            return '(NULL)', []
        return '(' + ','.join('?' for _ in values) + ')', values

    @staticmethod
    # Recursively satisfy foreign keys before inserting selected Datastreams.
    def _copy_fk_parents(source, target, table, where_sql, params, visited=None):
        """Copies foreign-key parent rows required by the selected rows."""
        if visited is None:
            visited = set()
        key = (table, where_sql, tuple(str(v) for v in params))
        if key in visited:
            return
        visited.add(key)
        if not ExportSdoByGeometry._table_exists(source, table):
            return
        if not ExportSdoByGeometry._table_exists(target, table):
            return

        qt = ExportSdoByGeometry._quote_identifier(table)
        fk_rows = source.execute(f'PRAGMA foreign_key_list({qt})').fetchall()
        for fk in fk_rows:
            parent_table = fk[2]
            child_column = fk[3]
            parent_column = fk[4] or 'guid'
            if not child_column or not parent_table:
                continue
            qc = ExportSdoByGeometry._quote_identifier(child_column)
            selected = source.execute(
                f'SELECT DISTINCT {qc} FROM {qt} '
                f'WHERE {where_sql} AND {qc} IS NOT NULL', params
            ).fetchall()
            values = [row[0] for row in selected]
            if not values:
                continue
            in_parent, parent_params = ExportSdoByGeometry._in_clause(values)
            parent_where = (
                f'{ExportSdoByGeometry._quote_identifier(parent_column)} IN {in_parent}'
            )
            ExportSdoByGeometry._copy_fk_parents(
                source, target, parent_table, parent_where, parent_params, visited
            )
            ExportSdoByGeometry._copy_rows(
                source, target, parent_table, parent_where, parent_params
            )

    # Execute validation, relational transfer and geometry-layer creation.
    def processAlgorithm(self, parameters, context, feedback):
        source_path = self.parameterAsFile(parameters, self.SOURCE, context)
        target_path = self.parameterAsFile(parameters, self.TARGET, context)
        geom_table = self.parameterAsString(parameters, self.GEOM_TABLE, context).strip()
        geom_index = self.parameterAsEnum(parameters, self.GEOM_TYPE, context)

        if not os.path.isfile(source_path):
            raise QgsProcessingException('Source GeoPackage not found: ' + source_path)
        if not os.path.isfile(target_path):
            raise QgsProcessingException(
                'Target GeoPackage not found. Create it first using the SoilWise DDL.'
            )
        if os.path.abspath(source_path) == os.path.abspath(target_path):
            raise QgsProcessingException('Source and target GeoPackages must be different.')
        if geom_index < 0 or geom_index >= len(self.GEOMETRY_WKB):
            raise QgsProcessingException('Unsupported geometry type selection.')

        # Open the user-selected source layer through the OGR GeoPackage provider.
        uri = f'{source_path}|layername={geom_table}'
        source_layer = QgsVectorLayer(uri, geom_table, 'ogr')
        if not source_layer.isValid():
            raise QgsProcessingException(
                f'Geometry layer "{geom_table}" was not found in the source GeoPackage.'
            )
        if source_layer.fields().indexOf('guid_soilderivedobject') < 0:
            raise QgsProcessingException(
                f'Layer "{geom_table}" has no guid_soilderivedobject field.'
            )

        # Reject an incorrect drop-down choice before any target data is changed.
        selected_wkb = self.GEOMETRY_WKB[geom_index]
        source_flat = QgsWkbTypes.flatType(source_layer.wkbType())
        selected_flat = QgsWkbTypes.flatType(selected_wkb)
        if source_flat != selected_flat:
            raise QgsProcessingException(
                'Selected geometry type does not match the source layer. '
                f'Selected: {self.GEOMETRY_LABELS[geom_index]}; '
                f'source: {QgsWkbTypes.displayString(source_layer.wkbType())}.'
            )

        feedback.pushInfo('Reading the geometry layer and collecting related SoilDerivedObject GUIDs...')
        # Cache only valid geometries and collect their parent SDO identifiers.
        features = []
        sdo_guids = set()
        for feature in source_layer.getFeatures():
            if feedback.isCanceled():
                break
            if not feature.hasGeometry() or feature.geometry().isEmpty():
                continue
            guid = feature['guid_soilderivedobject']
            if guid is None or str(guid).strip() == '':
                continue
            sdo_guids.add(str(guid))
            features.append(feature)

        if not sdo_guids:
            raise QgsProcessingException(
                'No non-empty geometries with guid_soilderivedobject were found.'
            )

        feedback.pushInfo(
            f'Found {len(features)} geometries linked to {len(sdo_guids)} SoilDerivedObjects.'
        )

        # Copy the relational rows first. This is essential when the geometry layer
        # has a foreign key to soilderivedobject.
        # Use SQLite for non-spatial tables; keep the source connection read-only.
        source = sqlite3.connect(f'file:{source_path}?mode=ro', uri=True)
        target = sqlite3.connect(target_path)
        source.row_factory = sqlite3.Row
        target.row_factory = sqlite3.Row

        try:
            target.execute('PRAGMA foreign_keys=ON')
            target.execute('BEGIN')

            # Insert parent SoilDerivedObjects first so later foreign keys are valid.
            in_sdo, sdo_params = self._in_clause(sorted(sdo_guids))
            sdo_count = self._copy_rows(
                source, target, 'soilderivedobject', f'guid IN {in_sdo}', sdo_params
            )
            target_sdo_guids = {
                str(row[0]) for row in target.execute(
                    f'SELECT guid FROM soilderivedobject WHERE guid IN {in_sdo}', sdo_params
                )
            }
            missing_sdos = sorted(sdo_guids - target_sdo_guids)
            if missing_sdos:
                preview = ', '.join(missing_sdos[:5])
                raise QgsProcessingException(
                    f'{len(missing_sdos)} SoilDerivedObject records could not be copied. '
                    f'First missing GUIDs: {preview}'
                )
            # Keep parent objects even if a later optional branch has a problem.
            target.commit()
            target.execute('BEGIN')

            # Datastreams whose feature of interest is one of the selected SDOs.
            # Select only Datastreams directly linked to the chosen SDO subset.
            ds_rows = source.execute(
                f'SELECT guid FROM datastream WHERE guid_soilderivedobject IN {in_sdo}',
                sdo_params
            ).fetchall() if self._table_exists(source, 'datastream') else []
            ds_guids = {str(row[0]) for row in ds_rows}
            in_ds, ds_params = self._in_clause(sorted(ds_guids))
            self._copy_fk_parents(
                source, target, 'datastream', f'guid IN {in_ds}', ds_params
            )
            ds_count = self._copy_rows(
                source, target, 'datastream', f'guid IN {in_ds}', ds_params
            )
            # Observations are restricted to the Datastream GUID set above.
            obs_count = self._copy_rows(
                source, target, 'observation', f'guid_datastream IN {in_ds}', ds_params
            )

            # Optional relationship tables are filtered against target parents.
            relation_count = 0

            # SDO -> observed SoilProfile. Skip rows whose profile is absent in target.
            if self._table_exists(source, 'isbasedonobservedsoilprofile') and self._table_exists(target, 'soilprofile'):
                target_profiles = {
                    str(row[0]) for row in target.execute(
                        'SELECT guid FROM soilprofile WHERE isderived=0'
                    )
                }
                in_profiles, profile_params = self._in_clause(target_profiles)
                relation_count += self._copy_rows(
                    source, target, 'isbasedonobservedsoilprofile',
                    f'guid_soilderivedobject IN {in_sdo} AND guid_soilprofile IN {in_profiles}',
                    sdo_params + profile_params
                )

            # SDO -> SoilBody. Skip rows whose SoilBody is absent in target.
            if self._table_exists(source, 'isbasedonsoilbody') and self._table_exists(target, 'soilbody'):
                target_bodies = {str(row[0]) for row in target.execute('SELECT guid FROM soilbody')}
                in_bodies, body_params = self._in_clause(target_bodies)
                relation_count += self._copy_rows(
                    source, target, 'isbasedonsoilbody',
                    f'guid_soilderivedobject IN {in_sdo} AND guid_soilbody IN {in_bodies}',
                    sdo_params + body_params
                )

            # SDO -> SDO. Both ends must already exist in the target.
            if self._table_exists(source, 'isbasedonsoilderivedobject'):
                target_sdos = {str(row[0]) for row in target.execute('SELECT guid FROM soilderivedobject')}
                in_target_sdo, target_sdo_params = self._in_clause(target_sdos)
                relation_count += self._copy_rows(
                    source, target, 'isbasedonsoilderivedobject',
                    f'guid_base IN {in_target_sdo} AND guid_related IN {in_target_sdo} '
                    f'AND (guid_base IN {in_sdo} OR guid_related IN {in_sdo})',
                    target_sdo_params + target_sdo_params + sdo_params + sdo_params
                )

            target.commit()
        except Exception as exc:
            target.rollback()
            raise QgsProcessingException(str(exc))
        finally:
            source.close()
            target.close()

        # Create/overwrite the requested geometry layer only after parent SDO rows exist.
        # Preserve source fields except any FID field, and always write geometries in EPSG:3035.
        # Recreate the geometry layer in the mandated SoilWise CRS.
        target_crs = QgsCoordinateReferenceSystem('EPSG:3035')
        # Preserve source attributes and order, deliberately excluding fid.
        output_fields = QgsFields()
        source_field_indexes = []
        for idx, field in enumerate(source_layer.fields()):
            if field.name().lower() == 'fid':
                continue
            output_fields.append(field)
            source_field_indexes.append(idx)

        # Replace only the named layer, never the complete target GeoPackage.
        options = QgsVectorFileWriter.SaveVectorOptions()
        options.driverName = 'GPKG'
        options.layerName = geom_table
        options.fileEncoding = 'UTF-8'
        options.actionOnExistingFile = QgsVectorFileWriter.CreateOrOverwriteLayer

        writer = QgsVectorFileWriter.create(
            target_path,
            output_fields,
            selected_wkb,
            target_crs,
            context.transformContext(),
            options
        )
        if writer.hasError() != QgsVectorFileWriter.NoError:
            raise QgsProcessingException('Cannot create target geometry layer: ' + writer.errorMessage())

        # Apply a real coordinate transformation when the source CRS differs.
        transform = None
        if source_layer.crs() != target_crs:
            transform = QgsCoordinateTransform(
                source_layer.crs(), target_crs, context.transformContext()
            )

        # Write new features so no provider-generated source FID is propagated.
        geometry_count = 0
        for source_feature in features:
            out_feature = QgsFeature(output_fields)
            out_feature.setAttributes([source_feature.attributes()[i] for i in source_field_indexes])
            geometry = source_feature.geometry()
            if transform is not None:
                geometry.transform(transform)
            out_feature.setGeometry(geometry)
            if not writer.addFeature(out_feature):
                message = writer.errorMessage()
                del writer
                raise QgsProcessingException('Failed while writing a geometry feature: ' + message)
            geometry_count += 1
        del writer

        feedback.pushInfo('Completed. Derived Soil Profiles were not processed.')
        return {
            self.OUT_SDO: sdo_count,
            self.OUT_GEOM: geometry_count,
            self.OUT_DS: ds_count,
            self.OUT_OBS: obs_count,
            self.OUT_REL: relation_count,
        }
