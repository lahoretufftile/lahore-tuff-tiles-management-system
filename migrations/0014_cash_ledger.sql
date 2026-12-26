-- Migration 0014: cash ledger rows match their source, and no balance goes below zero.
-- Source of truth: docs/phase-1. A failed rule aborts the whole D1 batch.

CREATE TRIGGER tr_cash_transactions__exact
BEFORE INSERT ON cash_transactions
BEGIN
  SELECT RAISE(ABORT, 'cash_row_does_not_match_source')
  WHERE NEW.reverses_transaction_id IS NULL AND NEW.customer_payment_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM customer_payments d WHERE d.id = NEW.customer_payment_id AND d.status = 'posted' AND d.cash_account_id = NEW.cash_account_id AND NEW.amount_paisa = d.amount_paisa);
  SELECT RAISE(ABORT, 'cash_row_does_not_match_source')
  WHERE NEW.reverses_transaction_id IS NULL AND NEW.customer_refund_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM customer_refunds d WHERE d.id = NEW.customer_refund_id AND d.status = 'posted' AND d.cash_account_id = NEW.cash_account_id AND NEW.amount_paisa = -d.amount_paisa AND (d.method <> 'cheque' OR d.cheque_state = 'cleared'));
  SELECT RAISE(ABORT, 'cash_row_does_not_match_source')
  WHERE NEW.reverses_transaction_id IS NULL AND NEW.supplier_payment_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM supplier_payments d WHERE d.id = NEW.supplier_payment_id AND d.status = 'posted' AND d.cash_account_id = NEW.cash_account_id AND NEW.amount_paisa = -d.amount_paisa AND (d.method IN ('cash', 'bank_transfer') OR d.cheque_state = 'cleared'));
  SELECT RAISE(ABORT, 'cash_row_does_not_match_source')
  WHERE NEW.reverses_transaction_id IS NULL AND NEW.supplier_refund_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM supplier_refunds d WHERE d.id = NEW.supplier_refund_id AND d.status = 'posted' AND d.cash_account_id = NEW.cash_account_id AND NEW.amount_paisa = d.amount_paisa);
  SELECT RAISE(ABORT, 'cash_row_does_not_match_source')
  WHERE NEW.reverses_transaction_id IS NULL AND NEW.expense_payment_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM expense_payments d WHERE d.id = NEW.expense_payment_id AND d.status = 'posted' AND d.cash_account_id = NEW.cash_account_id AND NEW.amount_paisa = -d.amount_paisa AND (d.method <> 'cheque' OR d.cheque_state = 'cleared'));
  SELECT RAISE(ABORT, 'cash_row_does_not_match_source')
  WHERE NEW.reverses_transaction_id IS NULL AND NEW.worker_advance_entry_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM worker_advance_entries d WHERE d.id = NEW.worker_advance_entry_id AND d.status = 'posted' AND d.cash_account_id = NEW.cash_account_id AND NEW.amount_paisa = CASE d.entry_type WHEN 'given' THEN -d.amount_paisa ELSE d.amount_paisa END);
  SELECT RAISE(ABORT, 'cash_row_does_not_match_source')
  WHERE NEW.reverses_transaction_id IS NULL AND NEW.money_transfer_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM money_transfers d WHERE d.id = NEW.money_transfer_id AND d.status = 'posted' AND (NEW.amount_paisa = -d.amount_paisa AND NEW.cash_account_id = d.from_account_id OR NEW.amount_paisa = d.amount_paisa AND NEW.cash_account_id = d.to_account_id));
  SELECT RAISE(ABORT, 'cash_row_does_not_match_source')
  WHERE NEW.reverses_transaction_id IS NULL AND NEW.money_entry_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM money_entries d WHERE d.id = NEW.money_entry_id AND d.status = 'posted' AND d.cash_account_id = NEW.cash_account_id AND NEW.amount_paisa = CASE WHEN d.entry_type IN ('opening_balance', 'owner_deposit', 'loan_received', 'loan_returned') THEN d.amount_paisa ELSE -d.amount_paisa END);
  SELECT RAISE(ABORT, 'reversal_does_not_match_original')
  WHERE NEW.reverses_transaction_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM cash_transactions o WHERE o.id = NEW.reverses_transaction_id AND o.reverses_transaction_id IS NULL AND o.cash_account_id = NEW.cash_account_id AND o.amount_paisa = -NEW.amount_paisa AND o.customer_payment_id IS NEW.customer_payment_id AND o.customer_refund_id IS NEW.customer_refund_id AND o.supplier_payment_id IS NEW.supplier_payment_id AND o.supplier_refund_id IS NEW.supplier_refund_id AND o.expense_payment_id IS NEW.expense_payment_id AND o.worker_advance_entry_id IS NEW.worker_advance_entry_id AND o.money_transfer_id IS NEW.money_transfer_id AND o.money_entry_id IS NEW.money_entry_id);
  SELECT RAISE(ABORT, 'reversal_without_void')
  WHERE NEW.reverses_transaction_id IS NOT NULL AND NEW.customer_payment_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM customer_payments d WHERE d.id = NEW.customer_payment_id AND d.status = 'void');
  SELECT RAISE(ABORT, 'reversal_without_void')
  WHERE NEW.reverses_transaction_id IS NOT NULL AND NEW.customer_refund_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM customer_refunds d WHERE d.id = NEW.customer_refund_id AND d.status = 'void');
  SELECT RAISE(ABORT, 'reversal_without_void')
  WHERE NEW.reverses_transaction_id IS NOT NULL AND NEW.supplier_payment_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM supplier_payments d WHERE d.id = NEW.supplier_payment_id AND d.status = 'void');
  SELECT RAISE(ABORT, 'reversal_without_void')
  WHERE NEW.reverses_transaction_id IS NOT NULL AND NEW.supplier_refund_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM supplier_refunds d WHERE d.id = NEW.supplier_refund_id AND d.status = 'void');
  SELECT RAISE(ABORT, 'reversal_without_void')
  WHERE NEW.reverses_transaction_id IS NOT NULL AND NEW.expense_payment_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM expense_payments d WHERE d.id = NEW.expense_payment_id AND d.status = 'void');
  SELECT RAISE(ABORT, 'reversal_without_void')
  WHERE NEW.reverses_transaction_id IS NOT NULL AND NEW.worker_advance_entry_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM worker_advance_entries d WHERE d.id = NEW.worker_advance_entry_id AND d.status = 'void');
  SELECT RAISE(ABORT, 'reversal_without_void')
  WHERE NEW.reverses_transaction_id IS NOT NULL AND NEW.money_transfer_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM money_transfers d WHERE d.id = NEW.money_transfer_id AND d.status = 'void');
  SELECT RAISE(ABORT, 'reversal_without_void')
  WHERE NEW.reverses_transaction_id IS NOT NULL AND NEW.money_entry_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM money_entries d WHERE d.id = NEW.money_entry_id AND d.status = 'void');
END;

CREATE TRIGGER tr_cash_transactions__funds
AFTER INSERT ON cash_transactions
WHEN NEW.amount_paisa < 0
BEGIN
  SELECT RAISE(ABORT, 'insufficient_funds')
  WHERE (SELECT COALESCE(SUM(amount_paisa), 0) FROM cash_transactions WHERE cash_account_id = NEW.cash_account_id)
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_payments WHERE cash_account_id = NEW.cash_account_id AND status = 'posted' AND cheque_state = 'pending')
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM expense_payments WHERE cash_account_id = NEW.cash_account_id AND status = 'posted' AND cheque_state = 'pending')
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM customer_refunds WHERE cash_account_id = NEW.cash_account_id AND status = 'posted' AND cheque_state = 'pending') < 0;
END;

CREATE TRIGGER tr_supplier_payments__cheque_reserves_funds
AFTER INSERT ON supplier_payments
WHEN NEW.method = 'cheque'
BEGIN
  SELECT RAISE(ABORT, 'insufficient_funds')
  WHERE (SELECT COALESCE(SUM(amount_paisa), 0) FROM cash_transactions WHERE cash_account_id = NEW.cash_account_id)
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_payments WHERE cash_account_id = NEW.cash_account_id AND status = 'posted' AND cheque_state = 'pending')
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM expense_payments WHERE cash_account_id = NEW.cash_account_id AND status = 'posted' AND cheque_state = 'pending')
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM customer_refunds WHERE cash_account_id = NEW.cash_account_id AND status = 'posted' AND cheque_state = 'pending') < 0;
END;

CREATE TRIGGER tr_customer_refunds__cheque_reserves_funds
AFTER INSERT ON customer_refunds
WHEN NEW.method = 'cheque'
BEGIN
  SELECT RAISE(ABORT, 'insufficient_funds')
  WHERE (SELECT COALESCE(SUM(amount_paisa), 0) FROM cash_transactions WHERE cash_account_id = NEW.cash_account_id)
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_payments WHERE cash_account_id = NEW.cash_account_id AND status = 'posted' AND cheque_state = 'pending')
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM expense_payments WHERE cash_account_id = NEW.cash_account_id AND status = 'posted' AND cheque_state = 'pending')
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM customer_refunds WHERE cash_account_id = NEW.cash_account_id AND status = 'posted' AND cheque_state = 'pending') < 0;
END;

CREATE TRIGGER tr_expense_payments__cheque_reserves_funds
AFTER UPDATE OF status ON expense_payments
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted' AND NEW.method = 'cheque'
BEGIN
  SELECT RAISE(ABORT, 'insufficient_funds')
  WHERE (SELECT COALESCE(SUM(amount_paisa), 0) FROM cash_transactions WHERE cash_account_id = NEW.cash_account_id)
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_payments WHERE cash_account_id = NEW.cash_account_id AND status = 'posted' AND cheque_state = 'pending')
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM expense_payments WHERE cash_account_id = NEW.cash_account_id AND status = 'posted' AND cheque_state = 'pending')
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM customer_refunds WHERE cash_account_id = NEW.cash_account_id AND status = 'posted' AND cheque_state = 'pending') < 0;
END;
