-- Bicycles have no registration number, so allow many bicycle rows with a blank one.
DROP INDEX IF EXISTS vehicles_registration_idx;
CREATE UNIQUE INDEX vehicles_registration_idx ON vehicles (upper(replace(registration_number, ' ', '')))
  WHERE type <> 'bicycle' AND btrim(registration_number) <> '';
