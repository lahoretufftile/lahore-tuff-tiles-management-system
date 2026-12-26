-- THROWAWAY PROBE TRIGGERS for the Stage A go/no-go checks.

CREATE TRIGGER p_doc_number_order BEFORE INSERT ON p_doc
BEGIN
  SELECT RAISE(ABORT, 'number_out_of_order')
  WHERE NEW.doc_seq <> (
    SELECT COALESCE(MAX(doc_seq), 0) + 1 FROM p_doc
    WHERE location_id = NEW.location_id AND doc_year = NEW.doc_year
  );
END;

-- Balance row first, then update: an upsert with a negative quantity would fail the CHECK.
CREATE TRIGGER p_movement_balance AFTER INSERT ON p_movement
BEGIN
  INSERT OR IGNORE INTO p_balance (item, qty) VALUES (NEW.item, 0);
  UPDATE p_balance SET qty = qty + NEW.qty WHERE item = NEW.item;
END;

-- Posting: several statements, CASE ... END inside the body, and a trigger chain.
CREATE TRIGGER p_doc_seal AFTER UPDATE OF status ON p_doc
WHEN NEW.status = 'posted' AND OLD.status = 'unsealed'
BEGIN
  SELECT CASE
    WHEN NEW.total_paisa <> (SELECT COALESCE(SUM(amount_paisa), 0) FROM p_line WHERE doc_id = NEW.id)
    THEN RAISE(ABORT, 'total_mismatch')
  END;
  INSERT INTO p_movement (item, qty, line_id)
  SELECT item, -qty, id FROM p_line WHERE doc_id = NEW.id;
END;

CREATE TRIGGER p_doc_posted_frozen BEFORE UPDATE ON p_doc
WHEN OLD.status <> 'unsealed' AND NOT (OLD.status = 'posted' AND NEW.status = 'void'
  AND NEW.total_paisa = OLD.total_paisa AND NEW.doc_seq = OLD.doc_seq)
BEGIN
  SELECT RAISE(ABORT, 'posted_row_is_frozen');
END;

CREATE TRIGGER p_doc_no_delete BEFORE DELETE ON p_doc
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER p_line_frozen BEFORE INSERT ON p_line
WHEN (SELECT status FROM p_doc WHERE id = NEW.doc_id) <> 'unsealed'
BEGIN
  SELECT RAISE(ABORT, 'posted_row_is_frozen');
END;
