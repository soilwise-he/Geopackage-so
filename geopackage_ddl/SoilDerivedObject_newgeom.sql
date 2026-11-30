/*
================================================================================
 SoilWise - SoilDerivedObject geometry tables
================================================================================

This script creates one separate GeoPackage feature table for each geometry type
supported by create_sdo_geometry_layer.py:

  1. POINT
  2. MULTIPOINT
  3. LINESTRING
  4. MULTILINESTRING
  5. POLYGON
  6. MULTIPOLYGON

Each block:
- creates a child geometry table linked to soilderivedobject(guid);
- uses EPSG:3035;
- registers the table in gpkg_contents;
- registers the geometry column in gpkg_geometry_columns;
- creates an index on the geometry column;
- generates a UUID-like GUID after insertion when guid is NULL;
- prevents modification of an existing GUID;
- applies ON DELETE CASCADE and ON UPDATE CASCADE to the parent relation.

IMPORTANT:
- Run only the blocks corresponding to the geometry layers you need.
- Change the table name consistently in every statement of a block if required.
- The parent table soilderivedobject and its guid field must already exist.
- Enable foreign-key enforcement before executing the script.
================================================================================
*/

PRAGMA foreign_keys = ON;


/*
================================================================================
 1. POINT GEOMETRY TABLE
================================================================================
Creates the 'soilderivedobject_point' feature table for point geometries linked to soilderivedobject.
The geometry records are child features of soilderivedobject and are removed or
updated automatically when the referenced parent GUID is deleted or changed.
================================================================================
*/

-- 1.1.1 - Create the POINT feature table
CREATE TABLE soilderivedobject_point (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    guid TEXT UNIQUE,
    geometry POINT NOT NULL,
    guid_soilderivedobject TEXT NOT NULL,
    CONSTRAINT fk_soilderivedobject_point_sdo
        FOREIGN KEY (guid_soilderivedobject)
        REFERENCES soilderivedobject (guid)
        ON DELETE CASCADE
        ON UPDATE CASCADE
);

-- 1.1.2 - Register the feature table in the GeoPackage contents catalogue
INSERT INTO gpkg_contents (
    table_name,
    data_type,
    identifier,
    description,
    last_change,
    min_x,
    min_y,
    max_x,
    max_y,
    srs_id
) VALUES (
    'soilderivedobject_point',
    'features',
    'soilderivedobject_point',
    'Point geometries linked to SoilDerivedObject',
    strftime('%Y-%m-%dT%H:%M:%fZ', 'now'),
    NULL,
    NULL,
    NULL,
    NULL,
    3035
);

-- 1.1.3 - Create the geometry-column index used by the Python tool
CREATE INDEX soilderivedobject_point_idx
    ON soilderivedobject_point (geometry);

-- 1.1.4 - Register the geometry type, CRS and dimensionality
INSERT INTO gpkg_geometry_columns (
    table_name,
    column_name,
    geometry_type_name,
    srs_id,
    z,
    m
) VALUES (
    'soilderivedobject_point',
    'geometry',
    'POINT',
    3035,
    0,
    0
);

-- 1.1.5 - Generate a UUID-like GUID when a record is inserted without one
CREATE TRIGGER soilderivedobject_point_geomguid
AFTER INSERT ON soilderivedobject_point
FOR EACH ROW
WHEN NEW.guid IS NULL
BEGIN
    UPDATE soilderivedobject_point
    SET guid = lower(
        (SELECT
            hex(randomblob(4)) || '-' ||
            hex(randomblob(2)) || '-' ||
            '4' || substr(hex(randomblob(2)), 2) || '-' ||
            substr('AB89', 1 + (abs(random()) % 4), 1) ||
            substr(hex(randomblob(2)), 2) || '-' ||
            hex(randomblob(6))
        )
    )
    WHERE rowid = NEW.rowid;
END;

-- 1.1.6 - Prevent changes to a GUID after its initial assignment
CREATE TRIGGER soilderivedobject_point_geomguidupdate
AFTER UPDATE OF guid ON soilderivedobject_point
FOR EACH ROW
WHEN OLD.guid IS NOT NULL
 AND NEW.guid IS NOT OLD.guid
BEGIN
    SELECT RAISE(ABORT, 'Cannot update guid column.');
END;


/*
================================================================================
 2. MULTI POINT GEOMETRY TABLE
================================================================================
Creates the 'soilderivedobject_multipoint' feature table for multipoint geometries linked to soilderivedobject.
The geometry records are child features of soilderivedobject and are removed or
updated automatically when the referenced parent GUID is deleted or changed.
================================================================================
*/

-- 1.2.1 - Create the MULTIPOINT feature table
CREATE TABLE soilderivedobject_multipoint (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    guid TEXT UNIQUE,
    geometry MULTIPOINT NOT NULL,
    guid_soilderivedobject TEXT NOT NULL,
    CONSTRAINT fk_soilderivedobject_multipoint_sdo
        FOREIGN KEY (guid_soilderivedobject)
        REFERENCES soilderivedobject (guid)
        ON DELETE CASCADE
        ON UPDATE CASCADE
);

-- 1.2.2 - Register the feature table in the GeoPackage contents catalogue
INSERT INTO gpkg_contents (
    table_name,
    data_type,
    identifier,
    description,
    last_change,
    min_x,
    min_y,
    max_x,
    max_y,
    srs_id
) VALUES (
    'soilderivedobject_multipoint',
    'features',
    'soilderivedobject_multipoint',
    'MultiPoint geometries linked to SoilDerivedObject',
    strftime('%Y-%m-%dT%H:%M:%fZ', 'now'),
    NULL,
    NULL,
    NULL,
    NULL,
    3035
);

-- 1.2.3 - Create the geometry-column index used by the Python tool
CREATE INDEX soilderivedobject_multipoint_idx
    ON soilderivedobject_multipoint (geometry);

-- 1.2.4 - Register the geometry type, CRS and dimensionality
INSERT INTO gpkg_geometry_columns (
    table_name,
    column_name,
    geometry_type_name,
    srs_id,
    z,
    m
) VALUES (
    'soilderivedobject_multipoint',
    'geometry',
    'MULTIPOINT',
    3035,
    0,
    0
);

-- 1.2.5 - Generate a UUID-like GUID when a record is inserted without one
CREATE TRIGGER soilderivedobject_multipoint_geomguid
AFTER INSERT ON soilderivedobject_multipoint
FOR EACH ROW
WHEN NEW.guid IS NULL
BEGIN
    UPDATE soilderivedobject_multipoint
    SET guid = lower(
        (SELECT
            hex(randomblob(4)) || '-' ||
            hex(randomblob(2)) || '-' ||
            '4' || substr(hex(randomblob(2)), 2) || '-' ||
            substr('AB89', 1 + (abs(random()) % 4), 1) ||
            substr(hex(randomblob(2)), 2) || '-' ||
            hex(randomblob(6))
        )
    )
    WHERE rowid = NEW.rowid;
END;

-- 1.2.6 - Prevent changes to a GUID after its initial assignment
CREATE TRIGGER soilderivedobject_multipoint_geomguidupdate
AFTER UPDATE OF guid ON soilderivedobject_multipoint
FOR EACH ROW
WHEN OLD.guid IS NOT NULL
 AND NEW.guid IS NOT OLD.guid
BEGIN
    SELECT RAISE(ABORT, 'Cannot update guid column.');
END;


/*
================================================================================
 3. LINESTRING GEOMETRY TABLE
================================================================================
Creates the 'soilderivedobject_linestring' feature table for linestring geometries linked to soilderivedobject.
The geometry records are child features of soilderivedobject and are removed or
updated automatically when the referenced parent GUID is deleted or changed.
================================================================================
*/

-- 1.3.1 - Create the LINESTRING feature table
CREATE TABLE soilderivedobject_linestring (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    guid TEXT UNIQUE,
    geometry LINESTRING NOT NULL,
    guid_soilderivedobject TEXT NOT NULL,
    CONSTRAINT fk_soilderivedobject_linestring_sdo
        FOREIGN KEY (guid_soilderivedobject)
        REFERENCES soilderivedobject (guid)
        ON DELETE CASCADE
        ON UPDATE CASCADE
);

-- 1.3.2 - Register the feature table in the GeoPackage contents catalogue
INSERT INTO gpkg_contents (
    table_name,
    data_type,
    identifier,
    description,
    last_change,
    min_x,
    min_y,
    max_x,
    max_y,
    srs_id
) VALUES (
    'soilderivedobject_linestring',
    'features',
    'soilderivedobject_linestring',
    'LineString geometries linked to SoilDerivedObject',
    strftime('%Y-%m-%dT%H:%M:%fZ', 'now'),
    NULL,
    NULL,
    NULL,
    NULL,
    3035
);

-- 1.3.3 - Create the geometry-column index used by the Python tool
CREATE INDEX soilderivedobject_linestring_idx
    ON soilderivedobject_linestring (geometry);

-- 1.3.4 - Register the geometry type, CRS and dimensionality
INSERT INTO gpkg_geometry_columns (
    table_name,
    column_name,
    geometry_type_name,
    srs_id,
    z,
    m
) VALUES (
    'soilderivedobject_linestring',
    'geometry',
    'LINESTRING',
    3035,
    0,
    0
);

-- 1.3.5 - Generate a UUID-like GUID when a record is inserted without one
CREATE TRIGGER soilderivedobject_linestring_geomguid
AFTER INSERT ON soilderivedobject_linestring
FOR EACH ROW
WHEN NEW.guid IS NULL
BEGIN
    UPDATE soilderivedobject_linestring
    SET guid = lower(
        (SELECT
            hex(randomblob(4)) || '-' ||
            hex(randomblob(2)) || '-' ||
            '4' || substr(hex(randomblob(2)), 2) || '-' ||
            substr('AB89', 1 + (abs(random()) % 4), 1) ||
            substr(hex(randomblob(2)), 2) || '-' ||
            hex(randomblob(6))
        )
    )
    WHERE rowid = NEW.rowid;
END;

-- 1.3.6 - Prevent changes to a GUID after its initial assignment
CREATE TRIGGER soilderivedobject_linestring_geomguidupdate
AFTER UPDATE OF guid ON soilderivedobject_linestring
FOR EACH ROW
WHEN OLD.guid IS NOT NULL
 AND NEW.guid IS NOT OLD.guid
BEGIN
    SELECT RAISE(ABORT, 'Cannot update guid column.');
END;


/*
================================================================================
 4. MULTI LINESTRING GEOMETRY TABLE
================================================================================
Creates the 'soilderivedobject_multilinestring' feature table for multilinestring geometries linked to soilderivedobject.
The geometry records are child features of soilderivedobject and are removed or
updated automatically when the referenced parent GUID is deleted or changed.
================================================================================
*/

-- 1.4.1 - Create the MULTILINESTRING feature table
CREATE TABLE soilderivedobject_multilinestring (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    guid TEXT UNIQUE,
    geometry MULTILINESTRING NOT NULL,
    guid_soilderivedobject TEXT NOT NULL,
    CONSTRAINT fk_soilderivedobject_multilinestring_sdo
        FOREIGN KEY (guid_soilderivedobject)
        REFERENCES soilderivedobject (guid)
        ON DELETE CASCADE
        ON UPDATE CASCADE
);

-- 1.4.2 - Register the feature table in the GeoPackage contents catalogue
INSERT INTO gpkg_contents (
    table_name,
    data_type,
    identifier,
    description,
    last_change,
    min_x,
    min_y,
    max_x,
    max_y,
    srs_id
) VALUES (
    'soilderivedobject_multilinestring',
    'features',
    'soilderivedobject_multilinestring',
    'MultiLineString geometries linked to SoilDerivedObject',
    strftime('%Y-%m-%dT%H:%M:%fZ', 'now'),
    NULL,
    NULL,
    NULL,
    NULL,
    3035
);

-- 1.4.3 - Create the geometry-column index used by the Python tool
CREATE INDEX soilderivedobject_multilinestring_idx
    ON soilderivedobject_multilinestring (geometry);

-- 1.4.4 - Register the geometry type, CRS and dimensionality
INSERT INTO gpkg_geometry_columns (
    table_name,
    column_name,
    geometry_type_name,
    srs_id,
    z,
    m
) VALUES (
    'soilderivedobject_multilinestring',
    'geometry',
    'MULTILINESTRING',
    3035,
    0,
    0
);

-- 1.4.5 - Generate a UUID-like GUID when a record is inserted without one
CREATE TRIGGER soilderivedobject_multilinestring_geomguid
AFTER INSERT ON soilderivedobject_multilinestring
FOR EACH ROW
WHEN NEW.guid IS NULL
BEGIN
    UPDATE soilderivedobject_multilinestring
    SET guid = lower(
        (SELECT
            hex(randomblob(4)) || '-' ||
            hex(randomblob(2)) || '-' ||
            '4' || substr(hex(randomblob(2)), 2) || '-' ||
            substr('AB89', 1 + (abs(random()) % 4), 1) ||
            substr(hex(randomblob(2)), 2) || '-' ||
            hex(randomblob(6))
        )
    )
    WHERE rowid = NEW.rowid;
END;

-- 1.4.6 - Prevent changes to a GUID after its initial assignment
CREATE TRIGGER soilderivedobject_multilinestring_geomguidupdate
AFTER UPDATE OF guid ON soilderivedobject_multilinestring
FOR EACH ROW
WHEN OLD.guid IS NOT NULL
 AND NEW.guid IS NOT OLD.guid
BEGIN
    SELECT RAISE(ABORT, 'Cannot update guid column.');
END;


/*
================================================================================
 5. POLYGON GEOMETRY TABLE
================================================================================
Creates the 'soilderivedobject_polygon' feature table for polygon geometries linked to soilderivedobject.
The geometry records are child features of soilderivedobject and are removed or
updated automatically when the referenced parent GUID is deleted or changed.
================================================================================
*/

-- 1.5.1 - Create the POLYGON feature table
CREATE TABLE soilderivedobject_polygon (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    guid TEXT UNIQUE,
    geometry POLYGON NOT NULL,
    guid_soilderivedobject TEXT NOT NULL,
    CONSTRAINT fk_soilderivedobject_polygon_sdo
        FOREIGN KEY (guid_soilderivedobject)
        REFERENCES soilderivedobject (guid)
        ON DELETE CASCADE
        ON UPDATE CASCADE
);

-- 1.5.2 - Register the feature table in the GeoPackage contents catalogue
INSERT INTO gpkg_contents (
    table_name,
    data_type,
    identifier,
    description,
    last_change,
    min_x,
    min_y,
    max_x,
    max_y,
    srs_id
) VALUES (
    'soilderivedobject_polygon',
    'features',
    'soilderivedobject_polygon',
    'Polygon geometries linked to SoilDerivedObject',
    strftime('%Y-%m-%dT%H:%M:%fZ', 'now'),
    NULL,
    NULL,
    NULL,
    NULL,
    3035
);

-- 1.5.3 - Create the geometry-column index used by the Python tool
CREATE INDEX soilderivedobject_polygon_idx
    ON soilderivedobject_polygon (geometry);

-- 1.5.4 - Register the geometry type, CRS and dimensionality
INSERT INTO gpkg_geometry_columns (
    table_name,
    column_name,
    geometry_type_name,
    srs_id,
    z,
    m
) VALUES (
    'soilderivedobject_polygon',
    'geometry',
    'POLYGON',
    3035,
    0,
    0
);

-- 1.5.5 - Generate a UUID-like GUID when a record is inserted without one
CREATE TRIGGER soilderivedobject_polygon_geomguid
AFTER INSERT ON soilderivedobject_polygon
FOR EACH ROW
WHEN NEW.guid IS NULL
BEGIN
    UPDATE soilderivedobject_polygon
    SET guid = lower(
        (SELECT
            hex(randomblob(4)) || '-' ||
            hex(randomblob(2)) || '-' ||
            '4' || substr(hex(randomblob(2)), 2) || '-' ||
            substr('AB89', 1 + (abs(random()) % 4), 1) ||
            substr(hex(randomblob(2)), 2) || '-' ||
            hex(randomblob(6))
        )
    )
    WHERE rowid = NEW.rowid;
END;

-- 1.5.6 - Prevent changes to a GUID after its initial assignment
CREATE TRIGGER soilderivedobject_polygon_geomguidupdate
AFTER UPDATE OF guid ON soilderivedobject_polygon
FOR EACH ROW
WHEN OLD.guid IS NOT NULL
 AND NEW.guid IS NOT OLD.guid
BEGIN
    SELECT RAISE(ABORT, 'Cannot update guid column.');
END;


/*
================================================================================
 6. MULTI POLYGON GEOMETRY TABLE
================================================================================
Creates the 'soilderivedobject_multipolygon' feature table for multipolygon geometries linked to soilderivedobject.
The geometry records are child features of soilderivedobject and are removed or
updated automatically when the referenced parent GUID is deleted or changed.
================================================================================
*/

-- 1.6.1 - Create the MULTIPOLYGON feature table
CREATE TABLE soilderivedobject_multipolygon (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    guid TEXT UNIQUE,
    geometry MULTIPOLYGON NOT NULL,
    guid_soilderivedobject TEXT NOT NULL,
    CONSTRAINT fk_soilderivedobject_multipolygon_sdo
        FOREIGN KEY (guid_soilderivedobject)
        REFERENCES soilderivedobject (guid)
        ON DELETE CASCADE
        ON UPDATE CASCADE
);

-- 1.6.2 - Register the feature table in the GeoPackage contents catalogue
INSERT INTO gpkg_contents (
    table_name,
    data_type,
    identifier,
    description,
    last_change,
    min_x,
    min_y,
    max_x,
    max_y,
    srs_id
) VALUES (
    'soilderivedobject_multipolygon',
    'features',
    'soilderivedobject_multipolygon',
    'MultiPolygon geometries linked to SoilDerivedObject',
    strftime('%Y-%m-%dT%H:%M:%fZ', 'now'),
    NULL,
    NULL,
    NULL,
    NULL,
    3035
);

-- 1.6.3 - Create the geometry-column index used by the Python tool
CREATE INDEX soilderivedobject_multipolygon_idx
    ON soilderivedobject_multipolygon (geometry);

-- 1.6.4 - Register the geometry type, CRS and dimensionality
INSERT INTO gpkg_geometry_columns (
    table_name,
    column_name,
    geometry_type_name,
    srs_id,
    z,
    m
) VALUES (
    'soilderivedobject_multipolygon',
    'geometry',
    'MULTIPOLYGON',
    3035,
    0,
    0
);

-- 1.6.5 - Generate a UUID-like GUID when a record is inserted without one
CREATE TRIGGER soilderivedobject_multipolygon_geomguid
AFTER INSERT ON soilderivedobject_multipolygon
FOR EACH ROW
WHEN NEW.guid IS NULL
BEGIN
    UPDATE soilderivedobject_multipolygon
    SET guid = lower(
        (SELECT
            hex(randomblob(4)) || '-' ||
            hex(randomblob(2)) || '-' ||
            '4' || substr(hex(randomblob(2)), 2) || '-' ||
            substr('AB89', 1 + (abs(random()) % 4), 1) ||
            substr(hex(randomblob(2)), 2) || '-' ||
            hex(randomblob(6))
        )
    )
    WHERE rowid = NEW.rowid;
END;

-- 1.6.6 - Prevent changes to a GUID after its initial assignment
CREATE TRIGGER soilderivedobject_multipolygon_geomguidupdate
AFTER UPDATE OF guid ON soilderivedobject_multipolygon
FOR EACH ROW
WHEN OLD.guid IS NOT NULL
 AND NEW.guid IS NOT OLD.guid
BEGIN
    SELECT RAISE(ABORT, 'Cannot update guid column.');
END;


/*
================================================================================
 End of script
================================================================================
The SQL creates the physical GeoPackage structures only. QGIS project-level
configuration performed by create_sdo_geometry_layer.py, including relations,
Relation Reference widgets, Drag and Drop forms, aliases, display expressions
and layer-tree placement, cannot be stored by these SQL statements alone.
================================================================================
*/
