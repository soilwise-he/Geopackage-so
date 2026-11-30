---
-- title: "Howto: Defining metadata for the fields in the GeoPackage template for INSPIRE Soil data"
-- date: 27/11/2026
-- author: Andrea Lachi - andrea.lachi@crea.gov.it
---

-- gpkg_metadata Table Definition SQL

CREATE TABLE gpkg_metadata (
  id INTEGER CONSTRAINT m_pk PRIMARY KEY ASC NOT NULL,
  md_scope TEXT NOT NULL DEFAULT 'dataset',
  md_standard_uri TEXT NOT NULL,
  mime_type TEXT NOT NULL DEFAULT 'text/xml',
  metadata TEXT NOT NULL DEFAULT ''
);


 --gpkg_metadata_reference Table Definition SQL

CREATE TABLE gpkg_metadata_reference (
  reference_scope TEXT NOT NULL,
  table_name TEXT,
  column_name TEXT,
  row_id_value INTEGER,
  timestamp DATETIME NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  md_file_id INTEGER NOT NULL,
  md_parent_id INTEGER,
  CONSTRAINT crmr_mfi_fk FOREIGN KEY (md_file_id) REFERENCES gpkg_metadata(id),
  CONSTRAINT crmr_mpi_fk FOREIGN KEY (md_parent_id) REFERENCES gpkg_metadata(id)
);


-- To enable reading and writing metadata in the GeoPackage:
-- Insert the GeoPackage file and ensure metadata support is enabled.

INSERT INTO gpkg_extensions (table_name, column_name, extension_name, definition, scope) VALUES ('gpkg_metadata', null, 'gpkg_metadata', 'http://www.geopackage.org/spec120/#extension_metadata', 'read-write');
INSERT INTO gpkg_extensions (table_name, column_name, extension_name, definition, scope) VALUES ('gpkg_metadata_reference', null, 'gpkg_metadata', 'http://www.geopackage.org/spec120/#extension_metadata', 'read-write');

-- To save metadata into the GeoPackage:
-- Open the Metadata tab.
-- At the bottom, click the "Metadata" button.
-- Select "Save to Default Location".


-------------------------------------------------------------------------------
-- Field-level metadata (WORKS):
-- Used for describing individual fields.
-------------------------------------------------------------------------------



CREATE TABLE gpkg_data_column_constraints (
  constraint_name TEXT NOT NULL,
  constraint_type TEXT NOT NULL, -- 'range' | 'enum' | 'glob'
  value TEXT,
  min NUMERIC,
  min_is_inclusive BOOLEAN, -- 0 = false, 1 = true
  max NUMERIC,
  max_is_inclusive BOOLEAN, -- 0 = false, 1 = true
  description TEXT,
  CONSTRAINT gdcc_ntv UNIQUE (constraint_name, constraint_type, value)
);



INSERT INTO gpkg_extensions (table_name, column_name, extension_name, definition, scope) VALUES ('gpkg_data_columns', null, 'gpkg_schema', 'http://www.geopackage.org/spec121/#extension_schema', 'read-write');
INSERT INTO gpkg_extensions (table_name, column_name, extension_name, definition, scope) VALUES ('gpkg_data_column_constraints', null, 'gpkg_schema', 'http://www.geopackage.org/spec121/#extension_schema', 'read-write');

-- SOIL SITE --
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilsite', 'id', 'Id', 'Identifier', 'Primary Key of the Table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilsite', 'guid', 'Guid', 'Guid', 'Universally unique identifier', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilsite', 'inspireid_localid', 'Inspire Id Local Id', 'Inspire Id Local Id', 'A local identifier, assigned by the data provider. The local identifier is unique within the namespace, that is no other spatial object carries the same unique identifier.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilsite', 'inspireid_namespace', 'Inspire Id Namespace', 'Inspire Id Namespace', 'Namespace uniquely identifying the data source of the spatial object.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilsite', 'inspireid_versionid', 'Inspire Id Version Id', 'Inspire Id Version Id', 'The identifier of the particular version of the spatial object, with a maximum length of 25 characters. If the specification of a spatial object type with an external object identifier includes life-cycle information, the version identifier is used to distinguish between the different versions of a spatial object. Within the set of all versions of a spatial object, the version identifier is unique.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilsite', 'soilinvestigationpurpose', 'Soil Investigation Purpose', 'Soil Investigation Purpose', 'Indication why a survey was conducted.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilsite', 'validfrom', 'Valid From', 'Valid From', 'The time when the phenomenon started to exist in the real world.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilsite', 'validto', 'Valid To', 'Valid To', 'The time from which the phenomenon no longer exists in the real world.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilsite', 'beginlifespanversion', 'Begin Lifespan Version', 'Begin Lifespan Version', 'Date and time at which this version of the spatial object was inserted or changed in the spatial data set.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilsite', 'endlifespanversion', 'End Lifespan Version', 'End Lifespan Version', 'Date and time at which this version of the spatial object was superseded or retired in the spatial data set.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilsite', 'geometry', 'Geometry', 'Geometry', 'Geometry.', null, null);

-- SOIL PLOT --
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilplot', 'id', 'Id', 'Identifier', 'Primary Key of the Table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilplot', 'guid', 'Guid', 'Guid', 'Universally unique identifier.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilplot', 'inspireid_localid', 'Inspire Id Local Id', 'Inspire Id Local Id', 'A local identifier, assigned by the data provider. The local identifier is unique within the namespace, that is no other spatial object carries the same unique identifier.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilplot', 'inspireid_namespace', 'Inspire Id Namespace', 'Inspire Id Namespace', 'Namespace uniquely identifying the data source of the spatial object.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilplot', 'inspireid_versionid', 'Inspire Id Version Id', 'Inspire Id Version Id', 'The identifier of the particular version of the spatial object, with a maximum length of 25 characters. If the specification of a spatial object type with an external object identifier includes life-cycle information, the version identifier is used to distinguish between the different versions of a spatial object. Within the set of all versions of a spatial object, the version identifier is unique.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilplot', 'soilplottype', 'Soil Plot Type ', 'Soil Plot Type ', 'Gives information on what kind of plot the observation of the soil is made on.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilplot', 'beginlifespanversion', 'Begin Lifespan Version', 'Begin Lifespan Version', 'Date and time at which this version of the spatial object was inserted or changed in the spatial data set.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilplot', 'endlifespanversion', 'End Lifespan Version', 'End Lifespan Version', 'Date and time at which this version of the spatial object was superseded or retired in the spatial data set.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilplot', 'locatedon', 'Located On', 'Located On', 'Foreign key to the SoilSite table, guid field.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilplot', 'soilplotlocation', 'Soil Plot Location', 'Soil Plot Location', 'Geometry.', null, null);

-- SOIL PROFILE --
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilprofile', 'id', 'Id', 'Identifier', 'Primary Key of the Table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilprofile', 'guid', 'Guid', 'Guid', 'Universally unique identifier.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilprofile', 'inspireid_localid', 'Inspire Id Local Id', 'Inspire Id Local Id', 'A local identifier, assigned by the data provider. The local identifier is unique within the namespace, that is no other spatial object carries the same unique identifier.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilprofile', 'inspireid_namespace', 'Inspire Id Namespace', 'Inspire Id Namespace', 'Namespace uniquely identifying the data source of the spatial object.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilprofile', 'inspireid_versionid', 'Inspire Id Version Id', 'Inspire Id Version Id', 'The identifier of the particular version of the spatial object, with a maximum length of 25 characters. If the specification of a spatial object type with an external object identifier includes life-cycle information, the version identifier is used to distinguish between the different versions of a spatial object. Within the set of all versions of a spatial object, the version identifier is unique.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilprofile', 'localidentifier', 'Local Identifier', 'Local Identifier', 'Unique identifier of the soil profile given by the data provider of the dataset.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilprofile', 'beginlifespanversion', 'Begin Lifespan Version', 'Begin Lifespan Version', 'Date and time at which this version of the spatial object was inserted or changed in the spatial data set.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilprofile', 'endlifespanversion', 'End Lifespan Version', 'End Lifespan Version', 'Date and time at which this version of the spatial object was superseded or retired in the spatial data set.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilprofile', 'validfrom', 'Valid From', 'Valid From', 'The time when the phenomenon started to exist in the real world.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilprofile', 'validto', 'Valid To', 'Valid To', 'The time from which the phenomenon no longer exists in the real world.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilprofile', 'isderived', 'Is Derived', 'Is Derived', 'Boolean value to indicate whether the record is of Derived or Observed type.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilprofile', 'wrbversion', 'Wrb Version', 'Wrb Version', 'Indicates the WRB classification version.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilprofile', 'wrbreferencesoilgroup', 'Wrb Reference Soil Group', 'Wrb Reference Soil Group', 'First level of classification of the World Reference Base for Soil Resources.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilprofile', 'isoriginalclassification', 'Is Original Classification', 'Is Original Classification', 'Boolean value to indicate whether the WRB classification system was the original classification system to describe the soil profile.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilprofile', 'location', 'Location', 'Location', 'Foreign key to the SoilPlot table, guid field.', null, null);

-- OTHER SOIL NAME TYPE --
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('othersoilnametype', 'id', 'Id', 'Identifier', 'Primary Key of the Table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('othersoilnametype', 'othersoilname_type', 'Other Soil Name Type', 'Other Soil Name Type', 'Name of the soil profile according to a specific classification scheme.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('othersoilnametype', 'guid', 'Guid', 'Guid', 'Universally unique identifier.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('othersoilnametype', 'othersoilname_class', 'Other Soil Name Class', 'Other Soil Name Class', 'Specific classification scheme.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('othersoilnametype', 'isoriginalclassification', 'Is Original Classification', 'Is Original Classification', 'Boolean value to indicate whether the specified classification scheme was the original classification scheme to describe the profile.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('othersoilnametype', 'othersoilname', 'Other Soil Name', 'Other Soil Name', 'Foreign key to the SoilProfile table, guid field.', null, null);

-- IS DERIVED FROM --
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('isderivedfrom', 'id', 'Id', 'Identifier', 'Primary Key of the Table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('isderivedfrom', 'guid_base', 'Base Id', 'Base Id', 'Foreign key to the SoilProfile table, guid field. - Derived Soil Profile.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('isderivedfrom', 'guid_related', 'Related Id', 'Related Id', 'Foreign key to the SoilProfile table, guid field. - Observed  Soil Profile.', null, null);

--SOIL BODY --
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilbody', 'id', 'Id', 'Identifier', 'Primary Key of the Table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilbody', 'guid', 'Guid', 'Guid', 'Universally unique identifier.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilbody', 'inspireid_localid', 'Inspire Id Local Id', 'Inspire Id Local Id', 'A local identifier, assigned by the data provider. The local identifier is unique within the namespace, that is no other spatial object carries the same unique identifier.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilbody', 'inspireid_namespace', 'Inspire Id Namespace', 'Inspire Id Namespace', 'Namespace uniquely identifying the data source of the spatial object.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilbody', 'inspireid_versionid', 'Inspire Id Version Id', 'Inspire Id Version Id', 'The identifier of the particular version of the spatial object, with a maximum length of 25 characters. If the specification of a spatial object type with an external object identifier includes life-cycle information, the version identifier is used to distinguish between the different versions of a spatial object. Within the set of all versions of a spatial object, the version identifier is unique.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilbody', 'beginlifespanversion', 'Begin Lifespan Version', 'Begin Lifespan Version', 'Date and time at which this version of the spatial object was inserted or changed in the spatial data set.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilbody', 'endlifespanversion', 'End Lifespan Version', 'End Lifespan Version', 'Date and time at which this version of the spatial object was superseded or retired in the spatial data set.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilbody', 'soilbodylabel', 'Soil Body Label', 'Soil Body Label', 'Label to identify the soil body according to the specified reference framework (metadata).', null, null);

--SOIL BODY GEOM --
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilbody_geom', 'id', 'Id', 'Identifier', 'Primary Key of the Table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilbody_geom', 'guid', 'Guid', 'Guid', 'Universally unique identifier.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilbody_geom', 'guid_soilbody', 'Id Soil Body', 'Id Soil Body', 'Foreign key to the SoilBody table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilbody_geom', 'geometry', 'geometry', 'Geometry', 'SoilBody Polygon geometry.', null, null);

--DERIVED PROFILE PRESENCE IN SOIL BODY --
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('derivedprofilepresenceinsoilbody', 'id', 'Id', 'Identifier', 'Primary Key of the Table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('derivedprofilepresenceinsoilbody', 'guid_soilbody', 'Id Soil Body', 'Id Soil Body', 'Foreign key to the SoilBody table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('derivedprofilepresenceinsoilbody', 'guid_soilprofile', 'Id Soil Profile', 'Id Soil Profile', 'Foreign key to the SoilProfile table, guid field.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('derivedprofilepresenceinsoilbody', 'lowervalue', 'Lower Value', 'Lower Value', 'Lower Value.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('derivedprofilepresenceinsoilbody', 'uppervalue', 'Upper Value', 'Upper Value', 'Upper Value.', null, null);

--SOIL DERIVED OBJECT-- 
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilderivedobject', 'id', 'Id', 'Identifier', 'Primary Key of the Table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilderivedobject', 'guid', 'Guid', 'Guid', 'Universally unique identifier.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilderivedobject', 'inspireid_localid', 'Inspire Id Local Id', 'Inspire Id Local Id', 'A local identifier, assigned by the data provider. The local identifier is unique within the namespace, that is no other spatial object carries the same unique identifier.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilderivedobject', 'inspireid_namespace', 'Inspire Id Namespace', 'Inspire Id Namespace', 'Namespace uniquely identifying the data source of the spatial object.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilderivedobject', 'inspireid_versionid', 'Inspire Id Version Id', 'Inspire Id Version Id', 'The identifier of the particular version of the spatial object, with a maximum length of 25 characters. If the specification of a spatial object type with an external object identifier includes life-cycle information, the version identifier is used to distinguish between the different versions of a spatial object. Within the set of all versions of a spatial object, the version identifier is unique.', null, null);
--INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilderivedobject', 'accessuri', 'Access Uri', 'Access Uri', 'SoilDerivedObject URI.', null, null);
--INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilderivedobject', 'geometry', 'Geometry.', 'Geometry.', 'Geometry.', null, null);

--SOIL DERIVED OBJECT GEOM --
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilderivedobject_geom', 'id', 'Id', 'Identifier', 'Primary Key of the Table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilderivedobject_geom', 'guid', 'Guid', 'Guid', 'Universally unique identifier.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilderivedobject_geom', 'geometry', 'Geometry', 'Geometry', 'Soilderivedobject MultiPolygon geometry.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('soilderivedobject_geom', 'guid_soilderivedobject', 'Id Soil Derived Object', 'Id Soil Derived Object', 'Foreign key to the Id Soilderivedobject table.', null, null);

--IS BASED ON OBSERVED SOIL PROFILE--
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('isbasedonobservedsoilprofile', 'id', 'Id', 'Identifier', 'Primary Key of the Table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('isbasedonobservedsoilprofile', 'guid_soilderivedobject', 'Id Soil Derived Object', 'Id Soil Derived Object', 'Foreign key to the SoilDerivedObject table, guid field.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('isbasedonobservedsoilprofile', 'guid_soilprofile', 'Id Soil Profile', 'Id Soil Profile', 'Foreign key to the SoilProfile table, guid field.', null, null);

--IS BASED ON SOIL BODY--
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('isbasedonsoilbody', 'id', 'Id', 'Identifier', 'Primary Key of the Table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('isbasedonsoilbody', 'guid_soilderivedobject', 'Id Soil Derived Object', 'Id Soil Derived Object', 'Foreign key to the SoilDerivedObject table, guid field.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('isbasedonsoilbody', 'guid_soilbody', 'Id Soil Body', 'Id Soil Body', 'Foreign key to the SoilBody table, guid field.', null, null);

--IS BASED ON SOIL DERIVED OBJECT--
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('isbasedonsoilderivedobject', 'id', 'Id', 'Identifier', 'Primary Key of the Table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('isbasedonsoilderivedobject', 'guid_base', 'Base Id', 'Base Id', 'Foreign key to the SoilDerivedObject table, guid field. - Base SoilDerivedObject.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('isbasedonsoilderivedobject', 'guid_related', 'Related Id', 'Related Id', 'Foreign key to the SoilDerivedObject table, guid field. - Derived SoilDerivedObject.', null, null);

--PROFILE ELEMENT--
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('profileelement', 'id', 'Id', 'Identifier', 'Primary Key of the Table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('profileelement', 'guid', 'Guid', 'Guid', 'Universally unique identifier.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('profileelement', 'inspireid_localid', 'Inspire Id Local Id', 'Inspire Id Local Id', 'A local identifier, assigned by the data provider. The local identifier is unique within the namespace, that is no other spatial object carries the same unique identifier.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('profileelement', 'inspireid_namespace', 'Inspire Id Namespace', 'Inspire Id Namespace', 'Namespace uniquely identifying the data source of the spatial object.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('profileelement', 'inspireid_versionid', 'Inspire Id Version Id', 'Inspire Id Version Id', 'The identifier of the particular version of the spatial object, with a maximum length of 25 characters. If the specification of a spatial object type with an external object identifier includes life-cycle information, the version identifier is used to distinguish between the different versions of a spatial object. Within the set of all versions of a spatial object, the version identifier is unique.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('profileelement', 'profileelementdepthrange_uppervalue', 'Profile Element Depth Range Upper Value', 'Profile Element Depth Range Upper Value', 'Upper depth of the profile element (layer or horizon) measured from the surface of a soil profile (in cm).', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('profileelement', 'profileelementdepthrange_lowervalue', 'Profile Element Depth Range Lower Value', 'Profile Element Depth Range Lower Value', 'Lower depth of the profile element (layer or horizon) measured from the surface of a soil profile (in cm).', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('profileelement', 'beginlifespanversion', 'Begin Lifespan Version', 'Begin Lifespan Version', 'Date and time at which this version of the spatial object was inserted or changed in the spatial data set.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('profileelement', 'endlifespanversion', 'End Lifespan Version', 'End Lifespan Version', 'Date and time at which this version of the spatial object was superseded or retired in the spatial data set.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('profileelement', 'layertype', 'Layer Type', 'Layer Type', 'Assignation of a layer according to the concept that fits its kind.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('profileelement', 'layerrocktype', 'Layer Rock Type', 'Layer Rock Type', 'Type of the material in which the layer developed.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('profileelement', 'layergenesisprocess', 'Layer Genesis Process', 'Layer Genesis Process', 'Last non-pedogenic process (geologic or anthropogenic) that coined the material composition and internal structure of the layer.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('profileelement', 'layergenesisenviroment', 'Layer Genesis Enviroment', 'Layer Genesis Enviroment', 'Setting in which the last non-pedogenic process (geologic or anthropogenic) that coined the material composition and internal structure of the layer took place.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('profileelement', 'layergenesisprocessstate', 'Layer Genesis Process State', 'Layer Genesis Process State', 'Indication whether the process specified in layerGenesisProcess is on-going or seized in the past.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('profileelement', 'profileelementtype', 'Profile Element Type', 'Profile Element Type', 'Boolean value to indicate whether the record is of Horizon or Layer type.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('profileelement', 'ispartof', 'Is Part Of', 'Is Part Of', 'Foreign key to the SoilProfile table, guid field.', null, null);


--FAO HORIZON NOTATION TYPE--
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('faohorizonnotationtype', 'id', 'Id', 'Identifier', 'Primary Key of the Table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('faohorizonnotationtype', 'faohorizondiscontinuity', 'Fao Horizon Discontinuity', 'Fao Horizon Discontinuity', 'Number used to indicate a discontinuity in the horizon notation.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('faohorizonnotationtype', 'guid', 'Guid', 'Guid', 'Universally unique identifier.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('faohorizonnotationtype', 'faohorizonmaster_1', 'First Fao Horizon Master', 'First Fao Horizon Master', 'First Symbol of the master part of the horizon notation.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('faohorizonnotationtype', 'faohorizonmaster_2', 'Second Fao Horizon Master', 'Second Fao Horizon Master', 'Second Symbol of the master part of the horizon notation.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('faohorizonnotationtype', 'faohorizonsubordinate_1', 'First Fao Horizon Subordinate', 'First Fao Horizon Subordinate', 'First Designations of subordinate distinctions and features within the master horizons and layers are based on profile characteristics observable in the field and are applied during the description of the soil at the site.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('faohorizonnotationtype', 'faohorizonsubordinate_2', 'Second Fao Horizon Subordinate', 'Second Fao Horizon Subordinate', 'Second Designations of subordinate distinctions and features within the master horizons and layers are based on profile characteristics observable in the field and are applied during the description of the soil at the site.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('faohorizonnotationtype', 'faohorizonsubordinate_3', 'Third Fao Horizon Subordinate', 'Third Fao Horizon Subordinate', 'Third Designations of subordinate distinctions and features within the master horizons and layers are based on profile characteristics observable in the field and are applied during the description of the soil at the site.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('faohorizonnotationtype', 'faohorizonvertical', 'Fao Horizon Vertical', 'Fao Horizon Vertical', 'Order number of the vertical subdivision in the horizon notation.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('faohorizonnotationtype', 'faoprime', 'Fao Prime', 'Fao Prime', 'A prime and double prime may be used to connotate master horizon symbol of the lower of two respectively three horizons having identical Arabic-numeral prefixes and letter combinations.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('faohorizonnotationtype', 'isoriginalclassification', 'Is Original Classification', 'Is Original Classification', 'Boolean value to indicate whether the FAO horizon notation was the original notation to describe the horizon.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('faohorizonnotationtype', 'guid_profileelement', 'Id Profile Element', 'Id Profile Element', 'Foreign key to the ProfileElement table,  guid field.', null, null);

--OTHER HORIZON NOTATION TYPE--
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('otherhorizonnotationtype', 'id', 'Id', 'Identifier', 'Primary Key of the Table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('otherhorizonnotationtype', 'guid', 'Guid', 'Guid', 'Universally unique identifier.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('otherhorizonnotationtype', 'horizonnotation', 'Horizon Notation', 'Horizon Notation', 'Notation characterizing the soil horizon according to a specified classification system.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('otherhorizonnotationtype', 'isoriginalclassification', 'Is Original Classification', 'Is Original Classification', 'Boolean value to indicate whether the specified horizon notation system was the original notation system to describe the horizon.', null, null);


--OTHER HORIZON PROFILE ELEMENT--
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('otherhorizon_profileelement', 'id', 'Id', 'Identifier', 'Primary Key of the Table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('otherhorizon_profileelement', 'guid_profileelement', 'Id Profile Element', 'Id Profile Element', 'Foreign key to the ProfileElement table, guid field.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('otherhorizon_profileelement', 'guid_otherhorizonnotationtype', 'Id Other Horizon Notation Type', 'Id Other Horizon Notation Type', 'Foreign key to the OtherhorizonNotationType table, guid field.', null, null);

--WRB QUALIFIER GROUP TYPE --
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('wrbqualifiergrouptype', 'id', 'Id', 'Identifier', 'Primary Key of the Table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('wrbqualifiergrouptype', 'guid', 'Guid', 'Guid', 'Universally unique identifier.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('wrbqualifiergrouptype', 'qualifierplace', 'Qualifier Place', 'Qualifier Place', 'Attribute to indicate the placement of the Qualifier with regard to the WRB reference soil group (RSG). The placement can be in front of the RSG i.e. prefix or it can be behind the RSG i.e. suffix.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('wrbqualifiergrouptype', 'wrbspecifier_1', 'First Wrb Specifier', 'First Wrb Specifier', 'First code that indicates the degree of expression of a qualifier or the depth range of which the qualifier applies.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('wrbqualifiergrouptype', 'wrbspecifier_2', 'Second Wrb Specifier', 'Second Wrb Specifier', 'Second code that indicates the degree of expression of a qualifier or the depth range of which the qualifier applies.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('wrbqualifiergrouptype', 'wrbversion', 'Wrb Version', 'Wrb Version', 'Indicates the WRB classification version.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('wrbqualifiergrouptype', 'wrbqualifier', 'Wrb Qualifier', 'Wrb Qualifier', 'Name element of WRB, 2nd level of classification.', null, null);

--WRB QUALIFIER GROUP PROFILE --
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('wrbqualifiergroup_profile', 'id', 'Id', 'Identifier', 'Primary Key of the Table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('wrbqualifiergroup_profile', 'guid_soilprofile', 'Id Soil Profile', 'Id Soil Profile', 'Foreign key to the SaoilProfile table, guid field.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('wrbqualifiergroup_profile', 'guid_wrbqualifiergrouptype', 'Id Wrb Qualifier Group Type', 'Id Wrb Qualifier Group Type', 'Foreign key to the WrbqualifierGroupType table, guid field.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('wrbqualifiergroup_profile', 'qualifierposition', 'Qualifier Position', 'Qualifier Position', 'Number to indicate the position of a qualifier with regard to the WRB reference soil group (RSG) it belongs to and with regard to its placement to that (RSG) i.e. as a prefix or a suffix.', null, null);

--CODELIST--
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('codelist', 'id', 'Id', 'Identifier', 'Codelist Voice Uri, and Primary Key of the Table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('codelist', 'label', 'Label', 'Label', 'A word or phrase used to name or describe something, often to identify or classify it.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('codelist', 'collection', 'Collection', 'Collection', 'Structured set of related elements, which share common characteristics and are managed with unique and persistent identifiers.', null, null);

--DASTREAM --
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('datastream', 'id', 'Id', 'Identifier', 'A unique, read-only attribute that serves as an identifier for the entity.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('datastream', 'guid', 'Guid', 'Guid', 'Universally unique identifier.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('datastream', 'name', 'Name', 'Name', 'A property provides a label for Datastream entity, commonly a descriptive name.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('datastream', 'definition', 'Definition', 'Definition', 'The URI linking the Datastream to an external definition. Dereferencing this URI SHOULD result in a representation of the definition of the Datastream.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('datastream', 'description', 'Description', 'Description', 'The description of the Datastream entity.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('datastream', 'type', 'Type', 'Type', 'Type of result produced by the Datastream. Allowed values are Quantity, Category, Boolean, Count and Text.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('datastream', 'codespace', 'Codespace', 'Codespace', 'The codespace defines the reference framework that specifies the set of valid values which can be used as results. It ensures that the meaning of each code is interpreted correctly within a given context.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('datastream', 'code_unitofmeasure', 'FK Unit Of Measure', 'FK Unit Of Measure','Foreign key to the Unit Of Measure table, code field.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('datastream', 'value_min', 'Minimum Value', 'Minimum Value', 'The minimum value defines the lowest numerical limit allowed within the data domain.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('datastream', 'value_max', 'Maximum Value', 'Maximum Value', 'The maximum value defines the highest numerical limit allowed within the data domain.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('datastream', 'phenomenontime_start', 'Start of Phenomenon', 'Start of Phenomenon', 'The start date of the temporal interval of the phenomenon times of all observations belonging to this Datastream. This is usually generated by the server.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('datastream', 'phenomenontime_end', 'End of Phenomenon', 'End of Phenomenon', 'The end date of the temporal interval of the phenomenon times of all observations belonging to this Datastream. This is usually generated by the server.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('datastream', 'resulttime_start', 'Result Time Start', 'Result Time Start', 'The start date of the temporal interval of the result times of all observations belonging to this Datastream. This is usually generated by the server.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('datastream', 'resulttime_end', 'Result Time End', 'Result Time End', 'The end date of the temporal interval of the result times of all observations belonging to this Datastream. This is usually generated by the server.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('datastream', 'guid_thing', 'FK Thing', 'FK Thing', 'Foreign key to the Thing table, guid field.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('datastream', 'guid_sensor', 'FK Sensor', 'FK Sensor', 'Foreign key to the Sensor table, guid field.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('datastream', 'guid_observedproperty', 'FK Observed Property', 'FK Observed Property', 'Foreign key to the Observed Property table, guid field.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('datastream', 'guid_soilsite', 'FK Feature Soil Site', 'FK Feature Soil Site', 'Foreign key to the Soil Site table, guid field.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('datastream', 'guid_soilprofile', 'FK Feature Soil Profile', 'FK Feature Soil Profile', 'Foreign key to the Soil Profile table, guid field.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('datastream', 'guid_profileelement', 'FK Feature Profile Element', 'FK Feature Profile Element', 'Foreign key to the Profile Elemen table, guid field.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('datastream', 'guid_soilderivedobject', 'FK Feature Soil Derived Object', 'FK Feature Soil Derived Object', 'Foreign key to the Soil Derived Object table, guid field.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('datastream', 'guid_observingprocedure', 'FK Observing Procedure', 'FK Observing Procedure', 'Foreign key to the Observing Procedure table, guid field.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('datastream', 'guid_sample', 'FK Sample', 'FK Sample', 'Foreign key to the Sample table, guid field.', null, null);

--OBSERVEDPROPERTY --
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('observedproperty', 'id', 'Id', 'Identifier', 'A unique, read-only attribute that serves as an identifier for the entity.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('observedproperty', 'guid', 'Guid', 'Guid', 'Persistent W3ID URI identifying the ObservedProperty.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('observedproperty', 'name', 'Name', 'Name', 'A property provides a label for ObservedProperty entity, commonly a descriptive name.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('observedproperty', 'definition', 'Definition', 'Definition', 'The URI of the ObservedProperty. Dereferencing this URI SHOULD result in a representation of the definition of the ObservedProperty. The definition SHOULD be unique in a service.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('observedproperty', 'description', 'Description', 'Description', 'A description about the ObservedProperty.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('observedproperty', 'source', 'Source', 'Source', 'Indicate the origin of the data. In the case of the insertion of new properties by the user, these will be marked with the label «Local».', null, null);

--UNITOFMEASURE --
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('unitofmeasure', 'id', 'Id', 'Identifier', 'A unique, read-only attribute that serves as an identifier for the entity.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('unitofmeasure', 'code', 'Code', 'Code', 'The Unified Code for Units of Measure is a code system intended to include all units of measures being contemporarily used in international science, engineering, and business.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('unitofmeasure', 'label', 'Label', 'Label', 'A word or phrase used to name or describe something, often to identify or classify it.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('unitofmeasure', 'symbol', 'Symbol', 'Symbol', 'Standardized, unambiguous string used to represent a unit of measure. Symbols are designed for machine-to-machine communication and ensure consistent interpretation of units across systems and applications.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('unitofmeasure', 'qudt_unit', 'Qudt Unit', 'Qudt Unit', 'QUDT code, unit expressed using QUDT (Quantities, Units, Dimensions, and Data Types). https://qudt.org/vocab/unit/', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('unitofmeasure', 'base_qudt_unit', 'Base Qudt Unit', 'Base Qudt Unit', 'Base QUDT unit to define conversionmultiplier & conversionoffset. Generally SI (International System of Units) apart from pH; m/m; mm/m; a. Conversion offset and multiplier are referred as conversion factors from the UCUM unit to the Base QUDT unit.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('unitofmeasure', 'base_qudt_label', 'Base Qudt Label', 'Base Qudt Label', 'QUDT label of the Base QUDT unit to define conversionmultiplier & conversionoffset. Generally SI (International System of Units) apart from pH; m/m; mm/m; a. Conversion offset and multiplier are referred as conversion factors from the UCUM unit to the Base QUDT unit.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('unitofmeasure', 'conversionoffset', 'Conversion Offset', 'Conversion Offset', 'Additive adjustment used when converting a value from the UCUM unit to the Base QUDT unit.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('unitofmeasure', 'conversionmultiplier', 'Conversion Multiplier', 'Conversion Multiplier', 'Numeric factor used to convert from the UCUM unit to the Base QUDT unit.', null, null);

--SENSOR --
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sensor', 'id', 'Id', 'Identifier', 'A unique, read-only attribute that serves as an identifier for the entity.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sensor', 'guid', 'Guid', 'Guid', 'Universally unique identifier.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sensor', 'name', 'Name', 'Name', 'A property provides a label for Sensor entity, commonly a descriptive name.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sensor', 'definition', 'Definition', 'Definition', 'The URI linking the Sensor to an external definition. Dereferencing this URI SHOULD result in a representation of the definition of the Sensor.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sensor', 'description', 'Description', 'Description', 'The description of the Sensor entity.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sensor', 'encodingtype', 'Encoding Type', 'Encoding Type', 'The encoding type of the metadata property. If the metadata field is present, an encodingType must be specified.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sensor', 'metadata', 'Metadata', 'Metadata', 'The detailed description of the Sensor or system. The metadata type is defined by encodingType.', null, null);


--THING --
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('thing', 'id', 'Id', 'Identifier', 'A unique, read-only attribute that serves as an identifier for the entity.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('thing', 'guid', 'Guid', 'Guid', 'Universally unique identifier.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('thing', 'name', 'Name', 'Name', 'A property provides a label for Thing entity, commonly a descriptive name.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('thing', 'definition', 'Definition', 'Definition', 'The URI linking the Thing to an external definition. Dereferencing this URI SHOULD result in a representation of the definition of the Thing.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('thing', 'description', 'Description', 'Description', 'This is a short description of the corresponding Thing entity.', null, null);


--OBSERVATION --
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('observation', 'id', 'Id', 'Identifier', 'A unique, read-only attribute that serves as an identifier for the entity.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('observation', 'phenomenontime_start', 'Start of Phenomenon', 'Start of Phenomenon', 'The time instant when the Observation happens, or the start time if it happens over a period.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('observation', 'guid', 'Guid', 'Guid', 'Universally unique identifier.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('observation', 'phenomenontime_end', 'End of Phenomenon', 'End of Phenomenon', 'The end time if the Observation happens over a period.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('observation', 'result_text', 'Result Value as Text', 'Result Value as Text', 'The estimated value of an ObservedProperty from the Observation, when the Type is Category or Text.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('observation', 'result_real', 'Result Value as Real', 'Result Value as Real', 'The estimated value of an ObservedProperty from the Observation, when the Type is Quantity or Count.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('observation', 'result_boolean', 'Result Value as Boolean', 'Result Value as Boolean', 'The estimated value of an ObservedProperty from the Observation, when the Type is Boolean.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('observation', 'resulttime', 'Result Time', 'Result Time', 'The time of the Observation’s result was generated.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('observation', 'validtime_start', 'Start Time of Validity Period', 'Start Time of Validity Period', 'The start time of the period during which the result may be used.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('observation', 'validtime_end', 'End Time of Validity Period', 'End Time of Validity Period', 'The end time of the period during which the result may be used.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('observation', 'guid_datastream', 'FK Datastream', 'FK Datastream', 'Foreign key to the Datastream table, guid field.', null, null);


--OBSERVING PROCEDURE --
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('observingprocedure', 'id', 'Id', 'Identifier', 'A unique, read-only attribute that serves as an identifier for the entity.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('observingprocedure', 'guid', 'Guid', 'Guid', 'Persistent W3ID URI identifying the ObservingProcedure.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('observingprocedure', 'name', 'Name', 'Name', 'A property provides a label for Observing Procedure entity, commonly a descriptive name.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('observingprocedure', 'definition', 'Definition', 'Definition', 'The URI linking the ObservingProcedure to an external definition. Dereferencing this URI SHOULD result in a representation of the definition of the ObservingProcedure.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('observingprocedure', 'description', 'Description', 'Description', 'This is a short description of the corresponding Observing Procedure entity.', null, null);


--OBSERVED PROCEDURE / OBSERVED PROPERTY --
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('obsprocedure_obsdproperty', 'id', 'Id', 'Identifier', 'A unique, read-only attribute that serves as an identifier for the entity.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('obsprocedure_obsdproperty', 'guid_observingprocedure', 'W3ID URI of the linked ObservingProcedure.', 'W3ID URI of the linked ObservingProcedure.', 'Foreign key to the  Procedure table, W3ID URI field.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('obsprocedure_obsdproperty', 'guid_observedproperty', 'W3ID URI of the linked ObservedProperty.', 'W3ID URI of the linked ObservedProperty.', 'Foreign key to the Observed Property table, W3ID URI field.', null, null);

--OBSERVED PROCEDURE / SENSOR --
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('obsprocedure_sensor', 'id', 'Id', 'Identifier', 'A unique, read-only attribute that serves as an identifier for the entity.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('obsprocedure_sensor', 'guid_observingprocedure', 'Id Procedure', 'Id Procedure', 'Foreign key to the  Procedure table, guid field.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('obsprocedure_sensor', 'guid_sensor', 'Id Sensor', 'Id Sensor', 'Foreign key to the Observed Sensor table, guid field.', null, null);

-- SAMPLER
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sampler', 'id', 'Id', 'Identifier', 'Primary key of the table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sampler', 'guid', 'Guid', 'Guid', 'Universally unique identifier of the sampler.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sampler', 'name', 'Name', 'Name', 'Human-readable name of the sampler used to collect the sample.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sampler', 'definition', 'Definition', 'Definition', 'URI that uniquely identifies or defines the sampler.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sampler', 'description', 'Description', 'Description', 'Human-readable description of the sampler, including relevant characteristics or intended use.', null, null);


-- SAMPLING PROCEDURE
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sampling_procedure', 'id', 'Id', 'Identifier', 'Primary key of the table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sampling_procedure', 'guid', 'Guid', 'Guid', 'Universally unique identifier of the sampling procedure.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sampling_procedure', 'name', 'Name', 'Name', 'Human-readable name of the procedure used to collect the sample.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sampling_procedure', 'definition', 'Definition', 'Definition', 'URI that uniquely identifies or defines the sampling procedure.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sampling_procedure', 'description', 'Description', 'Description', 'Human-readable description of the procedure used to collect the sample from the sampled feature.', null, null);


-- SAMPLE
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sample', 'id', 'Id', 'Identifier', 'Primary key of the table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sample', 'guid', 'Guid', 'Guid', 'Universally unique identifier of the sample.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sample', 'name', 'Name', 'Name', 'A property provides a label for Sample entity, commonly a descriptive name.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sample', 'sampledepthrange_uppervalue', 'Sample Depth Range Upper Value', 'Sample Depth Range Upper Value', 'Upper boundary of the depth interval from which the soil sample was collected, expressed as a positive depth measured downward from the soil surface.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sample', 'sampledepthrange_lowervalue', 'Sample Depth Range Lower Value', 'Sample Depth Range Lower Value', 'Lower boundary of the depth interval from which the soil sample was collected, expressed as a positive depth measured downward from the soil surface.', null, null);


-- SAMPLING
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sampling', 'id', 'Id', 'Identifier', 'Primary key of the table.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sampling', 'guid', 'Guid', 'Guid', 'Universally unique identifier of the sampling activity.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sampling', 'samplingtime', 'Sampling Time', 'Sampling Time', 'Date and time at which the soil material was collected during the sampling activity.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sampling', 'locatedon', 'Located On', 'Located On', 'Foreign key to the SoilPlot on which the sampling activity was carried out. It is mutually exclusive with Guid Profile Element.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sampling', 'guid_sample', 'Guid Sample', 'Sample', 'Foreign key to the sample produced by the sampling activity.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sampling', 'guid_sampler', 'Guid Sampler', 'Sampler', 'Foreign key to the sampler used during the sampling activity.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sampling', 'guid_sampling_procedure', 'Guid Sampling Procedure', 'Sampling Procedure', 'Foreign key to the procedure used to collect the sample.', null, null);
INSERT INTO gpkg_data_columns (table_name, column_name, name, title, description, mime_type, constraint_name) VALUES ('sampling', 'guid_profileelement', 'Guid Profile Element', 'Profile Element', 'Foreign key to the ProfileElement from which the sample was collected. It is mutually exclusive with Located On.', null, null);



UPDATE gpkg_contents SET identifier = 'Soil Sites', description = 'Areas or locations where soil investigations are carried out and for which soil information is collected. A SoilSite may contain one or more SoilPlots.' WHERE table_name = 'soilsite';
UPDATE gpkg_contents SET identifier = 'Soil Plots', description = 'Locations of specific soil investigations. A SoilPlot identifies the spatial position where an observed SoilProfile or a soil Sample is associated with a SoilSite.' WHERE table_name = 'soilplot';
UPDATE gpkg_contents SET identifier = 'Soil Profiles', description = 'Vertical representations of the soil composed of horizons or layers. A SoilProfile may be observed at a SoilPlot or derived from one or more observed profiles.' WHERE table_name = 'soilprofile';
UPDATE gpkg_contents SET identifier = 'Other Soil Names', description = 'Alternative soil names assigned to a SoilProfile according to a classification scheme other than the principal WRB classification.' WHERE table_name = 'othersoilnametype';
UPDATE gpkg_contents SET identifier = 'Derived Profile Sources', description = 'Associations linking a derived SoilProfile to the observed SoilProfiles from which it was derived.' WHERE table_name = 'isderivedfrom';
UPDATE gpkg_contents SET identifier = 'Samplers', description = 'Instruments, devices or sampling entities used to collect soil Samples.' WHERE table_name = 'sampler';
UPDATE gpkg_contents SET identifier = 'Sampling Procedures', description = 'Procedures or methods used to collect soil Samples from a SoilPlot or from a layer or horizon within a SoilProfile.' WHERE table_name = 'sampling_procedure';
UPDATE gpkg_contents SET identifier = 'Soil Samples', description = 'Physical samples of soil material collected during a Sampling activity, optionally identified by an INSPIRE identifier and a depth interval.' WHERE table_name = 'sample';
UPDATE gpkg_contents SET identifier = 'Sampling Activities', description = 'Activities that produce soil Samples and link each Sample to its Sampling Procedure, Sampler and sampling location, represented by either a SoilPlot or a ProfileElement.' WHERE table_name = 'sampling';
UPDATE gpkg_contents SET identifier = 'Soil Bodies', description = 'Delineated parts of the soil cover that are relatively homogeneous with regard to specified soil properties or classification criteria and are represented by one or more geometries.' WHERE table_name = 'soilbody';
UPDATE gpkg_contents SET identifier = 'Soil Body Geometries', description = 'MultiPolygon geometries representing the spatial extent of SoilBody objects.' WHERE table_name = 'soilbody_geom';
UPDATE gpkg_contents SET identifier = 'Derived Profile Presence in Soil Bodies', description = 'Associations describing the presence or proportion of a derived SoilProfile within a SoilBody, including lower and upper percentage estimates.' WHERE table_name = 'derivedprofilepresenceinsoilbody';
UPDATE gpkg_contents SET identifier = 'Soil Derived Objects', description = 'Non-directly observed soil objects derived from soil data and represented by point, line or polygon geometries through separate geometry records.' WHERE table_name = 'soilderivedobject';
UPDATE gpkg_contents SET identifier = 'Soil Derived Object Geometries', description = 'MultiPolygon geometries associated with SoilDerivedObject records.' WHERE table_name = 'soilderivedobject_geom';
UPDATE gpkg_contents SET identifier = 'Soil Derived Object Profile Sources', description = 'Associations linking a SoilDerivedObject to the observed SoilProfiles on which the derived object is based.' WHERE table_name = 'isbasedonobservedsoilprofile';
UPDATE gpkg_contents SET identifier = 'Soil Derived Object Soil Body Sources', description = 'Associations linking a SoilDerivedObject to the SoilBodies on which the derived object is based.' WHERE table_name = 'isbasedonsoilbody';
UPDATE gpkg_contents SET identifier = 'Soil Derived Object Dependencies', description = 'Associations linking a SoilDerivedObject to other SoilDerivedObjects used as source objects.' WHERE table_name = 'isbasedonsoilderivedobject';
UPDATE gpkg_contents SET identifier = 'Profile Elements', description = 'Horizons or layers forming part of a SoilProfile, described by their depth interval, element type and, for layers, genesis and lithological characteristics.' WHERE table_name = 'profileelement';
UPDATE gpkg_contents SET identifier = 'FAO Horizon Notations', description = 'FAO horizon designations associated with ProfileElements of type horizon, including master symbols, subordinate symbols, discontinuities, vertical subdivisions and prime symbols.' WHERE table_name = 'faohorizonnotationtype';
UPDATE gpkg_contents SET identifier = 'Other Horizon Notations', description = 'Horizon notations defined according to classification systems other than the FAO horizon notation.' WHERE table_name = 'otherhorizonnotationtype';
UPDATE gpkg_contents SET identifier = 'Other Horizon Notation Relations', description = 'Associations between ProfileElements of type horizon and their alternative horizon notations.' WHERE table_name = 'otherhorizon_profileelement';
UPDATE gpkg_contents SET identifier = 'WRB Qualifier Groups', description = 'WRB qualifier groups used for soil classification, including qualifier placement, qualifier, optional specifiers and the applicable WRB version.' WHERE table_name = 'wrbqualifiergrouptype';
UPDATE gpkg_contents SET identifier = 'Soil Profile WRB Qualifiers', description = 'Ordered associations between SoilProfiles and WRB qualifier groups used in their classification.' WHERE table_name = 'wrbqualifiergroup_profile';
UPDATE gpkg_contents SET identifier = 'Datastreams', description = 'Collections of Observations sharing the same ObservedProperty, Sensor, result type, unit or codespace and, optionally, ObservingProcedure and feature of interest.' WHERE table_name = 'datastream';
UPDATE gpkg_contents SET identifier = 'Units of Measure', description = 'Units used for numeric observation results, including UCUM codes, symbols, QUDT mappings and conversion parameters to a base QUDT unit.' WHERE table_name = 'unitofmeasure';
UPDATE gpkg_contents SET identifier = 'Observed Properties', description = 'Phenomena or properties observed or measured in soil-related Observations, identified by persistent W3ID URIs and described by human-readable labels and definitions.' WHERE table_name = 'observedproperty';
UPDATE gpkg_contents SET identifier = 'Sensors', description = 'Instruments, systems or processes that implement an observing procedure and generate observation results, with optional metadata and user-defined properties.' WHERE table_name = 'sensor';
UPDATE gpkg_contents SET identifier = 'Things', description = 'Physical or conceptual entities associated with Datastreams and described by a name, definition, description and user-defined properties.' WHERE table_name = 'thing';
UPDATE gpkg_contents SET identifier = 'Observations', description = 'Individual results produced for an ObservedProperty within a Datastream, including phenomenon time, result time, validity period and a typed result value.' WHERE table_name = 'observation';
UPDATE gpkg_contents SET identifier = 'Observing Procedures', description = 'Methods, protocols or procedures used to generate soil Observations, identified by persistent W3ID URIs.' WHERE table_name = 'observingprocedure';
UPDATE gpkg_contents SET identifier = 'Observing Procedure and Observed Property Relations', description = 'Allowed associations between ObservingProcedures and the ObservedProperties that they can determine.' WHERE table_name = 'obsprocedure_obsdproperty';
UPDATE gpkg_contents SET identifier = 'Observing Procedure and Sensor Relations', description = 'Associations between ObservingProcedures and the Sensors or systems that implement them.' WHERE table_name = 'obsprocedure_sensor';
UPDATE gpkg_contents SET identifier = 'Code Lists', description = 'Controlled vocabulary entries used by the GeoPackage, organised into named collections and represented by persistent identifiers and human-readable labels.' WHERE table_name = 'codelist';
