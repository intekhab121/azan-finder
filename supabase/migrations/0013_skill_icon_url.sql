-- Add icon_url column to skills_categories so admins can upload custom skill icons from gallery.
ALTER TABLE public.skills_categories
  ADD COLUMN IF NOT EXISTS icon_url text;
