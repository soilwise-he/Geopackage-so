# -*- coding: utf-8 -*-
"""
Selective SoilBody export tool for the QGIS Processing Toolbox.

The selected geometry table is the only initial filter. Each non-empty feature
with a populated ``guid_soilbody`` identifies a SoilBody to copy from the source
GeoPackage to an existing SoilWise target GeoPackage.

The algorithm copies the selected ``soilbody`` records first, then transfers
optional rows from ``derivedprofilepresenceinsoilbody`` only when the referenced
SoilProfile already exists in the target. Rows from ``isbasedonsoilbody`` are
copied only when both the selected SoilBody and the referenced
SoilDerivedObject exist in the target. This prevents foreign-key failures while
allowing the export to continue when optional related objects are unavailable.

Finally, the selected geometry layer is created or overwritten in the target
with the same name and attribute structure, excluding ``fid``. Geometries are
written in EPSG:3035 and transformed when the source CRS differs. The target
GeoPackage must already contain the non-spatial SoilWise schema.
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
    QgsProcessingParameterFile,
    QgsProcessingParameterString,
    QgsProcessingOutputNumber,
    QgsVectorFileWriter,
    QgsVectorLayer,
    QgsWkbTypes,
)


# Main Processing algorithm exposed in the QGIS Toolbox.
class ExportSoilBodyByGeometry(QgsProcessingAlgorithm):
    # Stable Processing parameter and output identifiers.
    SOURCE = 'SOURCE_GPKG'
    TARGET = 'TARGET_GPKG'
    GEOM_TABLE = 'GEOMETRY_TABLE'
    OUT_SOILBODY = 'COPIED_SOILBODY'
    OUT_GEOM = 'COPIED_GEOMETRIES'
    OUT_DPP = 'COPIED_DERIVED_PROFILE_PRESENCE'
    OUT_REL = 'COPIED_RELATIONSHIPS'

    # SoilBody geometry layers are always MULTIPOLYGON.
    GEOMETRY_WKB = QgsWkbTypes.MultiPolygon

    def tr(self, text):
        return QCoreApplication.translate('ExportSoilBodyByGeometry', text)

    def createInstance(self):
        return ExportSoilBodyByGeometry()

    def name(self):
        return 'export_soilbody_by_geometry'

    def displayName(self):
        return self.tr('Export SoilBody by geometry layer')

    def group(self):
        return self.tr('SoilWise Geopackage Tools')

    def groupId(self):
        return 'soilwise_gpkg_tools'

    def shortHelpString(self):
        """Returns the concise HTML help displayed by QGIS Processing."""
        return self.tr(
            "<h3>Export SoilBody by geometry layer</h3>"
            "<p>Exports a spatial subset of the SoilWise model using one SoilBody "
            "geometry table as the only selection filter.</p>"
            "<h4>Required inputs</h4>"
            "<ul>"
            "<li><b>Source GeoPackage</b>: contains the selected geometry layer and "
            "the related SoilWise records.</li>"
            "<li><b>Target GeoPackage</b>: must already contain the non-spatial "
            "SoilWise schema.</li>"
            "<li><b>Geometry table name</b>: source layer containing "
            "<code>guid_soilbody</code>.</li>"
            "</ul>"
            "<h4>Exported content</h4>"
            "<p>For each non-empty geometry with a valid "
            "<code>guid_soilbody</code>, the tool copies the corresponding "
            "<code>soilbody</code> record.</p>"
            "<p>Rows from <code>derivedprofilepresenceinsoilbody</code> are copied "
            "only when the referenced SoilProfile already exists in the target. "
            "Rows from <code>isbasedonsoilbody</code> are copied only when the "
            "referenced SoilDerivedObject exists in the target. Missing optional "
            "parents are skipped without interrupting the export.</p>"
            "<h4>Geometry output</h4>"
            "<p>The selected geometry layer is created or overwritten in the target "
            "with the same layer name, fields and field order, except for "
            "<code>fid</code>. Geometries are written in "
            "<b>ETRS89-extended / LAEA Europe (EPSG:3035)</b> and transformed when "
            "the source CRS differs.</p>"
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
            defaultValue='soilbody_geom'
        ))
        self.addOutput(QgsProcessingOutputNumber(self.OUT_SOILBODY, self.tr('Copied SoilBodies')))
        self.addOutput(QgsProcessingOutputNumber(self.OUT_GEOM, self.tr('Copied geometries')))
        self.addOutput(QgsProcessingOutputNumber(
            self.OUT_DPP, self.tr('Copied Derived Profile Presence rows')
        ))
        self.addOutput(QgsProcessingOutputNumber(
            self.OUT_REL, self.tr('Copied isbasedonsoilbody rows')
        ))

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
        q = 'PRAGMA table_info(' + ExportSoilBodyByGeometry._quote_identifier(table) + ')'
        return [row[1] for row in conn.execute(q)]

    @staticmethod
    # Copy only columns shared by source and target, ignoring existing rows.
    def _copy_rows(source, target, table, where_sql='1=1', params=()):
        """Copies rows with matching columns. Returns inserted-row count."""
        if not ExportSoilBodyByGeometry._table_exists(source, table):
            return 0
        if not ExportSoilBodyByGeometry._table_exists(target, table):
            return 0

        src_cols = ExportSoilBodyByGeometry._columns(source, table)
        tgt_cols = set(ExportSoilBodyByGeometry._columns(target, table))
        cols = [c for c in src_cols if c in tgt_cols]
        if not cols:
            return 0

        qt = ExportSoilBodyByGeometry._quote_identifier(table)
        qcols = ', '.join(ExportSoilBodyByGeometry._quote_identifier(c) for c in cols)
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
        if not ExportSoilBodyByGeometry._table_exists(source, table):
            return
        if not ExportSoilBodyByGeometry._table_exists(target, table):
            return

        qt = ExportSoilBodyByGeometry._quote_identifier(table)
        fk_rows = source.execute(f'PRAGMA foreign_key_list({qt})').fetchall()
        for fk in fk_rows:
            parent_table = fk[2]
            child_column = fk[3]
            parent_column = fk[4] or 'guid'
            if not child_column or not parent_table:
                continue
            qc = ExportSoilBodyByGeometry._quote_identifier(child_column)
            selected = source.execute(
                f'SELECT DISTINCT {qc} FROM {qt} '
                f'WHERE {where_sql} AND {qc} IS NOT NULL', params
            ).fetchall()
            values = [row[0] for row in selected]
            if not values:
                continue
            in_parent, parent_params = ExportSoilBodyByGeometry._in_clause(values)
            parent_where = (
                f'{ExportSoilBodyByGeometry._quote_identifier(parent_column)} IN {in_parent}'
            )
            ExportSoilBodyByGeometry._copy_fk_parents(
                source, target, parent_table, parent_where, parent_params, visited
            )
            ExportSoilBodyByGeometry._copy_rows(
                source, target, parent_table, parent_where, parent_params
            )

    # Execute validation, relational transfer and geometry-layer creation.
    # Execute validation, relational transfer and geometry-layer creation.
    def processAlgorithm(self, parameters, context, feedback):
        source_path = self.parameterAsFile(parameters, self.SOURCE, context)
        target_path = self.parameterAsFile(parameters, self.TARGET, context)
        geom_table = self.parameterAsString(parameters, self.GEOM_TABLE, context).strip()

        # Validate files and prevent accidental in-place operations.
        if not os.path.isfile(source_path):
            raise QgsProcessingException('Source GeoPackage not found: ' + source_path)
        if not os.path.isfile(target_path):
            raise QgsProcessingException(
                'Target GeoPackage not found. Create it first using the SoilWise DDL.'
            )
        if os.path.abspath(source_path) == os.path.abspath(target_path):
            raise QgsProcessingException('Source and target GeoPackages must be different.')

        # Open the geometry table selected by the user through the OGR provider.
        uri = f'{source_path}|layername={geom_table}'
        source_layer = QgsVectorLayer(uri, geom_table, 'ogr')
        if not source_layer.isValid():
            raise QgsProcessingException(
                f'Geometry layer "{geom_table}" was not found in the source GeoPackage.'
            )
        if source_layer.fields().indexOf('guid_soilbody') < 0:
            raise QgsProcessingException(
                f'Layer "{geom_table}" has no guid_soilbody field.'
            )

        # SoilBody geometry is fixed by the data model to MULTIPOLYGON.
        selected_wkb = self.GEOMETRY_WKB
        source_flat = QgsWkbTypes.flatType(source_layer.wkbType())
        if source_flat != QgsWkbTypes.MultiPolygon:
            raise QgsProcessingException(
                'The SoilBody geometry layer must be MULTIPOLYGON; '
                f'source: {QgsWkbTypes.displayString(source_layer.wkbType())}.'
            )

        # Cache only valid geometries and use their foreign keys as the SoilBody filter.
        feedback.pushInfo('Reading geometry features and collecting SoilBody GUIDs...')
        features = []
        soilbody_guids = set()
        for feature in source_layer.getFeatures():
            if feedback.isCanceled():
                break
            if not feature.hasGeometry() or feature.geometry().isEmpty():
                continue
            guid = feature['guid_soilbody']
            if guid is None or str(guid).strip() == '':
                continue
            soilbody_guids.add(str(guid))
            features.append(feature)

        if not soilbody_guids:
            raise QgsProcessingException(
                'No non-empty geometries with guid_soilbody were found.'
            )
        feedback.pushInfo(
            f'Found {len(features)} geometries linked to '
            f'{len(soilbody_guids)} SoilBodies.'
        )

        # Use SQLite for non-spatial rows and hold the source connection read-only.
        source = sqlite3.connect(f'file:{source_path}?mode=ro', uri=True)
        target = sqlite3.connect(target_path)
        source.row_factory = sqlite3.Row
        target.row_factory = sqlite3.Row

        try:
            target.execute('PRAGMA foreign_keys=ON')
            target.execute('BEGIN')

            # Copy parent SoilBody rows before writing their geometry child records.
            in_bodies, body_params = self._in_clause(sorted(soilbody_guids))
            soilbody_count = self._copy_rows(
                source, target, 'soilbody', f'guid IN {in_bodies}', body_params
            )
            target_body_guids = {
                str(row[0]) for row in target.execute(
                    f'SELECT guid FROM soilbody WHERE guid IN {in_bodies}', body_params
                )
            }
            missing_bodies = sorted(soilbody_guids - target_body_guids)
            if missing_bodies:
                preview = ', '.join(missing_bodies[:5])
                raise QgsProcessingException(
                    f'{len(missing_bodies)} SoilBody records could not be copied. '
                    f'First missing GUIDs: {preview}'
                )

            # Preserve copied parents even if a later optional relation cannot be inserted.
            target.commit()
            target.execute('BEGIN')

            derived_presence_count = 0
            if (
                self._table_exists(source, 'derivedprofilepresenceinsoilbody')
                and self._table_exists(target, 'derivedprofilepresenceinsoilbody')
                and self._table_exists(target, 'soilprofile')
            ):
                # Copy presence rows only for SoilProfiles already available in target.
                target_profiles = {
                    str(row[0]) for row in target.execute('SELECT guid FROM soilprofile')
                }
                in_profiles, profile_params = self._in_clause(target_profiles)
                derived_presence_count = self._copy_rows(
                    source,
                    target,
                    'derivedprofilepresenceinsoilbody',
                    f'guid_soilbody IN {in_bodies} '
                    f'AND guid_soilprofile IN {in_profiles}',
                    body_params + profile_params,
                )

            relation_count = 0
            if (
                self._table_exists(source, 'isbasedonsoilbody')
                and self._table_exists(target, 'isbasedonsoilbody')
                and self._table_exists(target, 'soilderivedobject')
            ):
                # Copy SDO-to-SoilBody links only when the SDO exists in the target.
                target_sdos = {
                    str(row[0]) for row in target.execute('SELECT guid FROM soilderivedobject')
                }
                in_sdos, sdo_params = self._in_clause(target_sdos)
                relation_count = self._copy_rows(
                    source,
                    target,
                    'isbasedonsoilbody',
                    f'guid_soilbody IN {in_bodies} '
                    f'AND guid_soilderivedobject IN {in_sdos}',
                    body_params + sdo_params,
                )

            target.commit()
        except Exception as exc:
            target.rollback()
            raise QgsProcessingException(str(exc))
        finally:
            source.close()
            target.close()

        # Recreate the selected geometry layer after all parent SoilBodies exist.
        target_crs = QgsCoordinateReferenceSystem('EPSG:3035')

        # Preserve source fields and order while deliberately excluding fid.
        output_fields = QgsFields()
        source_field_indexes = []
        for idx, field in enumerate(source_layer.fields()):
            if field.name().lower() == 'fid':
                continue
            output_fields.append(field)
            source_field_indexes.append(idx)

        # Replace only this layer and never overwrite the complete target GeoPackage.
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
            options,
        )
        if writer.hasError() != QgsVectorFileWriter.NoError:
            raise QgsProcessingException(
                'Cannot create target geometry layer: ' + writer.errorMessage()
            )

        # Apply a real transformation when source coordinates are not EPSG:3035.
        transform = None
        if source_layer.crs() != target_crs:
            transform = QgsCoordinateTransform(
                source_layer.crs(), target_crs, context.transformContext()
            )

        # Create new output features so the source provider FID is never propagated.
        geometry_count = 0
        for source_feature in features:
            out_feature = QgsFeature(output_fields)
            out_feature.setAttributes(
                [source_feature.attributes()[i] for i in source_field_indexes]
            )
            geometry = source_feature.geometry()
            if transform is not None:
                geometry.transform(transform)
            out_feature.setGeometry(geometry)
            if not writer.addFeature(out_feature):
                message = writer.errorMessage()
                del writer
                raise QgsProcessingException(
                    'Failed while writing a geometry feature: ' + message
                )
            geometry_count += 1
        del writer

        feedback.pushInfo('SoilBody geometry export completed.')
        return {
            self.OUT_SOILBODY: soilbody_count,
            self.OUT_GEOM: geometry_count,
            self.OUT_DPP: derived_presence_count,
            self.OUT_REL: relation_count,
        }
