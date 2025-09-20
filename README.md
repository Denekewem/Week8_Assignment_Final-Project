/* ===========================================================================
   LIBRARY MANAGEMENT SYSTEM
   ---------------------------------------------------------------------------
   Demonstrates:
     - Proper normalization and constraints
     - 1–1, 1–M, and M–M relationships
     - Sensible indexing and referential actions
   =========================================================================== */
   /* ===========================================================================
   NOTES ON RELATIONSHIPS
   ---------------------------------------------------------------------------
   - 1–1: members ↔ member_cards (member_id is UNIQUE in member_cards)
   - 1–M: branches → copies, members → loans, books → copies
   - M–M: books ↔ authors (book_authors), books ↔ categories (book_categories)
   - Referential actions:
       * CASCADE where child rows should follow parent deletes (e.g., book_authors)
       * RESTRICT where business rules prevent deletion if children exist (e.g., copies)
       * SET NULL where history is kept but link can drop (e.g., loans.staff_id)
   =========================================================================== */
