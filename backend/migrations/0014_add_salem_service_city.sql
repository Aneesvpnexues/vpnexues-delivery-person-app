-- Add Salem, Tamil Nadu to the India service-city directory.
-- Prepared only; confirm the owner-approved SQL migration history before applying remotely.
-- City suggestions are enabled; hub operations require separately configured hubs.

INSERT INTO public.cities (name, state, country_code)
VALUES ('Salem', 'Tamil Nadu', 'IN')
ON CONFLICT (name) DO NOTHING;
