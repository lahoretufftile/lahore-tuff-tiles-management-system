-- Migration 0013: expenses, worker advances, loans, money entries and transfers.
-- Source of truth: docs/phase-1. A failed rule aborts the whole D1 batch.

CREATE TRIGGER tr_expenses__seal_checks
BEFORE UPDATE OF status ON expenses
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  SELECT RAISE(ABORT, 'splits_do_not_add_up')
  WHERE NEW.amount_paisa IS NOT (SELECT SUM(amount_paisa) FROM expense_splits WHERE expense_id = NEW.id);
  SELECT RAISE(ABORT, 'owner_only')
  WHERE NEW.replaces_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM employees e WHERE e.id = NEW.created_by AND e.is_owner = 1);
END;

CREATE TRIGGER tr_expenses__void_checks
BEFORE UPDATE OF status ON expenses
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  SELECT RAISE(ABORT, 'reverse_allocations_first')
  WHERE EXISTS (SELECT 1 FROM expense_payment_allocations a JOIN expense_payments p ON p.id = a.expense_payment_id WHERE a.expense_id = OLD.id AND a.status = 'active' AND p.status = 'posted');
  SELECT RAISE(ABORT, 'void_deductions_first')
  WHERE EXISTS (SELECT 1 FROM worker_advance_entries WHERE expense_id = OLD.id AND status = 'posted');
END;

CREATE TRIGGER tr_expense_payment_allocations__insert_checks
BEFORE INSERT ON expense_payment_allocations
BEGIN
  SELECT RAISE(ABORT, 'allocation_must_start_active')
  WHERE NEW.status <> 'active';
  SELECT RAISE(ABORT, 'payment_or_expense_not_open')
  WHERE NOT EXISTS (SELECT 1 FROM expense_payments p, expenses e WHERE p.id = NEW.expense_payment_id AND e.id = NEW.expense_id AND p.status IN ('unsealed', 'posted') AND p.cheque_state IS NOT 'bounced' AND e.status = 'posted');
  SELECT RAISE(ABORT, 'over_allocation_of_payment')
  WHERE NEW.amount_paisa + (SELECT COALESCE(SUM(amount_paisa), 0) FROM expense_payment_allocations WHERE expense_payment_id = NEW.expense_payment_id AND status = 'active') > (SELECT amount_paisa FROM expense_payments WHERE id = NEW.expense_payment_id);
  SELECT RAISE(ABORT, 'over_payment_of_expense')
  WHERE NEW.amount_paisa + ((SELECT COALESCE(SUM(a.amount_paisa), 0) FROM expense_payment_allocations a JOIN expense_payments p ON p.id = a.expense_payment_id
        WHERE a.expense_id = NEW.expense_id AND a.status = 'active' AND p.status = 'posted' AND p.cheque_state IS NOT 'bounced')
      + (SELECT COALESCE(SUM(amount_paisa), 0) FROM worker_advance_entries WHERE expense_id = NEW.expense_id AND status = 'posted')) > (SELECT amount_paisa FROM expenses WHERE id = NEW.expense_id);
END;

CREATE TRIGGER tr_expense_payment_allocations__only_reversal
BEFORE UPDATE ON expense_payment_allocations
BEGIN
  SELECT RAISE(ABORT, 'allocation_can_only_be_reversed')
  WHERE NOT (OLD.status = 'active' AND NEW.status = 'reversed' AND NEW.reversal_reason IS NOT NULL) OR NEW.id IS NOT OLD.id OR NEW.expense_payment_id IS NOT OLD.expense_payment_id OR NEW.expense_id IS NOT OLD.expense_id OR NEW.amount_paisa IS NOT OLD.amount_paisa OR NEW.created_by IS NOT OLD.created_by;
END;

CREATE TRIGGER tr_expense_payments__seal_checks
BEFORE UPDATE OF status ON expense_payments
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  SELECT RAISE(ABORT, 'allocations_do_not_add_up')
  WHERE NEW.amount_paisa IS NOT (SELECT SUM(amount_paisa) FROM expense_payment_allocations WHERE expense_payment_id = NEW.id AND status = 'active');
  SELECT RAISE(ABORT, 'cheque_starts_pending')
  WHERE NEW.method = 'cheque' AND NEW.cheque_state IS NOT 'pending';
  SELECT RAISE(ABORT, 'over_payment_of_expense')
  WHERE EXISTS (SELECT 1 FROM expense_payment_allocations n JOIN expenses e ON e.id = n.expense_id WHERE n.expense_payment_id = NEW.id AND n.status = 'active'
        AND (e.status <> 'posted' OR n.amount_paisa + ((SELECT COALESCE(SUM(a.amount_paisa), 0) FROM expense_payment_allocations a JOIN expense_payments p ON p.id = a.expense_payment_id
        WHERE a.expense_id = e.id AND a.status = 'active' AND p.status = 'posted' AND p.cheque_state IS NOT 'bounced')
      + (SELECT COALESCE(SUM(amount_paisa), 0) FROM worker_advance_entries WHERE expense_id = e.id AND status = 'posted')) > e.amount_paisa));
END;

CREATE TRIGGER tr_expense_payments__cash
AFTER UPDATE OF status ON expense_payments
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  INSERT INTO cash_transactions (id, cash_account_id, amount_paisa, txn_date, expense_payment_id, created_at)
  SELECT substr(hex(randomblob(13)), 1, 26), NEW.cash_account_id, -NEW.amount_paisa, NEW.payment_date, NEW.id, datetime('now')
  WHERE NEW.method <> 'cheque';
END;

CREATE TRIGGER tr_expense_payments__cleared
AFTER UPDATE OF cheque_state ON expense_payments
WHEN OLD.cheque_state IS 'pending' AND NEW.cheque_state = 'cleared'
BEGIN
  INSERT INTO cash_transactions (id, cash_account_id, amount_paisa, txn_date, expense_payment_id, created_at)
  VALUES (substr(hex(randomblob(13)), 1, 26), NEW.cash_account_id, -NEW.amount_paisa, NEW.cheque_state_date, NEW.id, datetime('now'));
END;

CREATE TRIGGER tr_expense_payments__void_effects
AFTER UPDATE OF status ON expense_payments
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  INSERT INTO cash_transactions (id, cash_account_id, amount_paisa, txn_date, customer_payment_id, customer_refund_id, supplier_payment_id, supplier_refund_id, expense_payment_id, worker_advance_entry_id, money_transfer_id, money_entry_id, reverses_transaction_id, created_at)
  SELECT substr(hex(randomblob(13)), 1, 26), cash_account_id, -amount_paisa, date('now', '+5 hours'), customer_payment_id, customer_refund_id, supplier_payment_id, supplier_refund_id, expense_payment_id, worker_advance_entry_id, money_transfer_id, money_entry_id, id, datetime('now')
  FROM cash_transactions WHERE expense_payment_id = NEW.id AND reverses_transaction_id IS NULL;
END;

CREATE TRIGGER tr_worker_advance_entries__insert_checks
BEFORE INSERT ON worker_advance_entries
BEGIN
  SELECT RAISE(ABORT, 'above_advance_balance')
  WHERE NEW.entry_type IN ('repaid', 'deducted_from_wages') AND NEW.amount_paisa > (SELECT COALESCE(SUM(CASE WHEN entry_type IN ('opening', 'given') THEN amount_paisa ELSE -amount_paisa END), 0) FROM worker_advance_entries WHERE worker_id = NEW.worker_id AND status = 'posted');
  SELECT RAISE(ABORT, 'over_payment_of_expense')
  WHERE NEW.expense_id IS NOT NULL AND (NOT EXISTS (SELECT 1 FROM expenses WHERE id = NEW.expense_id AND status = 'posted') OR NEW.amount_paisa + ((SELECT COALESCE(SUM(a.amount_paisa), 0) FROM expense_payment_allocations a JOIN expense_payments p ON p.id = a.expense_payment_id
        WHERE a.expense_id = NEW.expense_id AND a.status = 'active' AND p.status = 'posted' AND p.cheque_state IS NOT 'bounced')
      + (SELECT COALESCE(SUM(amount_paisa), 0) FROM worker_advance_entries WHERE expense_id = NEW.expense_id AND status = 'posted')) > (SELECT amount_paisa FROM expenses WHERE id = NEW.expense_id));
END;

CREATE TRIGGER tr_worker_advance_entries__cash
AFTER INSERT ON worker_advance_entries
WHEN NEW.entry_type IN ('given', 'repaid')
BEGIN
  INSERT INTO cash_transactions (id, cash_account_id, amount_paisa, txn_date, worker_advance_entry_id, created_at)
  VALUES (substr(hex(randomblob(13)), 1, 26), NEW.cash_account_id, CASE NEW.entry_type WHEN 'given' THEN -NEW.amount_paisa ELSE NEW.amount_paisa END, NEW.entry_date, NEW.id, datetime('now'));
END;

CREATE TRIGGER tr_worker_advance_entries__void_checks
BEFORE UPDATE OF status ON worker_advance_entries
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  SELECT RAISE(ABORT, 'above_advance_balance')
  WHERE OLD.entry_type IN ('opening', 'given') AND OLD.amount_paisa > (SELECT COALESCE(SUM(CASE WHEN entry_type IN ('opening', 'given') THEN amount_paisa ELSE -amount_paisa END), 0) FROM worker_advance_entries WHERE worker_id = OLD.worker_id AND status = 'posted');
END;

CREATE TRIGGER tr_worker_advance_entries__void_effects
AFTER UPDATE OF status ON worker_advance_entries
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  INSERT INTO cash_transactions (id, cash_account_id, amount_paisa, txn_date, customer_payment_id, customer_refund_id, supplier_payment_id, supplier_refund_id, expense_payment_id, worker_advance_entry_id, money_transfer_id, money_entry_id, reverses_transaction_id, created_at)
  SELECT substr(hex(randomblob(13)), 1, 26), cash_account_id, -amount_paisa, date('now', '+5 hours'), customer_payment_id, customer_refund_id, supplier_payment_id, supplier_refund_id, expense_payment_id, worker_advance_entry_id, money_transfer_id, money_entry_id, id, datetime('now')
  FROM cash_transactions WHERE worker_advance_entry_id = NEW.id AND reverses_transaction_id IS NULL;
END;

CREATE TRIGGER tr_money_entries__insert_checks
BEFORE INSERT ON money_entries
BEGIN
  SELECT RAISE(ABORT, 'loan_direction_mismatch')
  WHERE NEW.loan_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM loans l WHERE l.id = NEW.loan_id AND (l.direction = 'received' AND NEW.entry_type IN ('loan_received', 'loan_repaid', 'opening_loan') OR l.direction = 'given' AND NEW.entry_type IN ('loan_given', 'loan_returned', 'opening_loan')));
END;

CREATE TRIGGER tr_money_entries__cash
AFTER INSERT ON money_entries
WHEN NEW.entry_type <> 'opening_loan'
BEGIN
  INSERT INTO cash_transactions (id, cash_account_id, amount_paisa, txn_date, money_entry_id, created_at)
  VALUES (substr(hex(randomblob(13)), 1, 26), NEW.cash_account_id, CASE WHEN NEW.entry_type IN ('opening_balance', 'owner_deposit', 'loan_received', 'loan_returned') THEN NEW.amount_paisa ELSE -NEW.amount_paisa END, NEW.entry_date, NEW.id, datetime('now'));
END;

CREATE TRIGGER tr_money_entries__void_effects
AFTER UPDATE OF status ON money_entries
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  INSERT INTO cash_transactions (id, cash_account_id, amount_paisa, txn_date, customer_payment_id, customer_refund_id, supplier_payment_id, supplier_refund_id, expense_payment_id, worker_advance_entry_id, money_transfer_id, money_entry_id, reverses_transaction_id, created_at)
  SELECT substr(hex(randomblob(13)), 1, 26), cash_account_id, -amount_paisa, date('now', '+5 hours'), customer_payment_id, customer_refund_id, supplier_payment_id, supplier_refund_id, expense_payment_id, worker_advance_entry_id, money_transfer_id, money_entry_id, id, datetime('now')
  FROM cash_transactions WHERE money_entry_id = NEW.id AND reverses_transaction_id IS NULL;
END;

CREATE TRIGGER tr_money_transfers__insert_checks
BEFORE INSERT ON money_transfers
BEGIN
  SELECT RAISE(ABORT, 'collection_number_only_from_unit_cash_box')
  WHERE (NEW.doc_no IS NOT NULL) <> (EXISTS (SELECT 1 FROM cash_accounts a WHERE a.id = NEW.from_account_id AND a.account_type = 'cash' AND a.location_id IS NOT (SELECT id FROM locations WHERE code = 'HO')));
  SELECT RAISE(ABORT, 'wrong_number_location')
  WHERE NEW.location_id IS NOT (SELECT location_id FROM cash_accounts WHERE id = NEW.from_account_id);
  SELECT RAISE(ABORT, 'unit_cash_goes_to_head_office')
  WHERE EXISTS (SELECT 1 FROM cash_accounts a WHERE a.id = NEW.from_account_id AND a.account_type = 'cash' AND a.location_id IS NOT (SELECT id FROM locations WHERE code = 'HO')) AND (SELECT location_id FROM cash_accounts WHERE id = NEW.to_account_id) IS NOT (SELECT id FROM locations WHERE code = 'HO');
END;

CREATE TRIGGER tr_money_transfers__cash
AFTER INSERT ON money_transfers
BEGIN
  INSERT INTO cash_transactions (id, cash_account_id, amount_paisa, txn_date, money_transfer_id, created_at)
  VALUES (substr(hex(randomblob(13)), 1, 26), NEW.from_account_id, -NEW.amount_paisa, NEW.transfer_date, NEW.id, datetime('now'));
  INSERT INTO cash_transactions (id, cash_account_id, amount_paisa, txn_date, money_transfer_id, created_at)
  VALUES (substr(hex(randomblob(13)), 1, 26), NEW.to_account_id, NEW.amount_paisa, NEW.transfer_date, NEW.id, datetime('now'));
END;

CREATE TRIGGER tr_money_transfers__void_effects
AFTER UPDATE OF status ON money_transfers
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  INSERT INTO cash_transactions (id, cash_account_id, amount_paisa, txn_date, customer_payment_id, customer_refund_id, supplier_payment_id, supplier_refund_id, expense_payment_id, worker_advance_entry_id, money_transfer_id, money_entry_id, reverses_transaction_id, created_at)
  SELECT substr(hex(randomblob(13)), 1, 26), cash_account_id, -amount_paisa, date('now', '+5 hours'), customer_payment_id, customer_refund_id, supplier_payment_id, supplier_refund_id, expense_payment_id, worker_advance_entry_id, money_transfer_id, money_entry_id, id, datetime('now')
  FROM cash_transactions WHERE money_transfer_id = NEW.id AND reverses_transaction_id IS NULL;
END;
