ALTER TABLE public.hadith_books
  ADD COLUMN IF NOT EXISTS category text NOT NULL DEFAULT 'hadith_book';

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'hadith_books_category_check'
  ) THEN
    ALTER TABLE public.hadith_books
      ADD CONSTRAINT hadith_books_category_check CHECK (category IN ('hadith_book', 'book'));
  END IF;
END $$;

UPDATE public.hadith_books SET category = 'book' WHERE book_id = 'book_status_of_women';
