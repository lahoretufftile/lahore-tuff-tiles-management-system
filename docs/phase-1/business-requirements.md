# Lahore Tuff Tiles — Phase 1 Business Requirements

> **Recorded copy of the owner's completed questionnaire, received 24 December 2026.** Its text is unchanged
> below. Later owner decisions replace parts of it: see
> [owner-decisions.md](owner-decisions.md), "Part 1D". In short: invoices are one per physical delivery
> (section 3); there is no production costing per product and no finished-stock cost value (sections 4 and 8);
> profit and loss deducts materials used; there is no tax.

**Status:** Business questionnaire completed  
**Scope:** Phase 1  
**Technology:** React, TypeScript, Tailwind CSS, Cloudflare Workers and D1  
**Development approach:** Cloud-based; no paid services or Supabase.

> **Later change (X-108):** customers do not pay by cheque. Where the text below lists cheque for customer
> payments, it is superseded.

## 1. Locations

The business has four locations:

- Head Office (HO)
- Jalebi Chowk (JC)
- Phatak (PH)
- Plant (PL)

HO handles central administration, sales records, purchases, supplier payments and expenses. It does not hold physical stock.

JC, PH and PL manufacture products, maintain raw-material and finished-product stock, supply customer orders and receive customer cash.

No stock transfers between manufacturing units are required.

## 2. Users and permissions

Five named users:

1. Munir Ahmed — CEO
2. Zain Munira — GM Sales
3. Husnain Munir — GM Sales
4. Umer — GM Sales
5. Abeer — Manager

Login rules:

- Employees share an employee username and password.
- Each employee selects their own name after login.
- Munir Ahmed has a separate owner username and password.
- Only Munir Ahmed can add, remove or change employees.
- Only Munir Ahmed holds the owner PIN.
- All users have broad software access, with sensitive actions protected by the owner PIN.
- Every important action must identify the user who performed it.
- Employees cannot change their own passwords.

## 3. Customers and sales

- Anyone can create customers.
- Customer name, phone number and address are recorded.
- Multiple phone numbers and addresses are supported.
- Every customer has an individual outstanding balance.
- Credit sales and partial customer payments are supported.
- One payment can cover multiple invoices.
- Walk-in customers must also have a customer account.
- One invoice can contain products supplied by multiple manufacturing units.
- Use one combined customer invoice, not separate invoices for each supplying unit.
- Munir Ahmed alone can edit or cancel invoices.
- Invoice changes and cancellations retain their history.
- Customer returns are supported.
- Returned stock increases only when products physically arrive at the relevant unit.
- Customer-wise sales, outstanding balances and payment histories are required.
- Customer payments are mainly received at HO.

### Pricing and invoices

- Selling prices may differ by customer.
- Prices may differ according to size, thickness, colour and design.
- Prices can be changed while creating an invoice.
- Product-level and invoice-level discounts are supported.
- Customers may have different discount rates.
- No mandatory owner PIN for discounts above a threshold was approved.
- Invoices show product name, size, design, quantity, rate and total.
- Delivery charges appear separately.
- Invoice printing is required sometimes.
- Support A4 and smaller receipt-paper printing.
- Show business name, address and phone number; no logo.
- Support cash, bank transfer and cheque payments.
- Record bank account or payment reference for bank payments.
- Paid amount, remaining balance and payment status on invoices still require explicit confirmation.
- Do not automatically calculate profit on each individual customer invoice.

## 4. Production and inventory

Maintain separate stock for JC, PH and PL.

Each unit has:

- Raw-material stock.
- Finished-product stock.
- Production records.
- Physical stock-count adjustments.

Production:

- Automatically consumes raw materials from the producing unit.
- Records quantity produced.
- Supports different products, sizes, colours, thicknesses and designs.
- Supports creating and changing recipes whenever required.
- Records damaged or wasted materials.
- Adds finished products only after production is completed.

Stock rules:

- Stock decreases when goods are physically dispatched.
- Stock increases when goods physically arrive.
- No negative stock.
- Stock adjustments require Munir Ahmed's PIN and a reason.
- Physical stock counting is available whenever required.
- Maintain complete stock movement history.
- Low-stock alerts for raw materials and finished products.
- Opening stock is entered separately for each location when it joins the software.

Inventory reporting:

- Opening stock, received, used, sold and closing stock.
- Raw-material purchase-cost valuation.
- Finished-product production-cost valuation.
- Daily, weekly, monthly and yearly production reports.

## 5. Orders and deliveries

- Customers can place orders before manufacturing when needed.
- Order statuses: Pending, In Production, Ready and Delivered.
- One order may contain multiple products and designs.
- One order can be delivered in multiple deliveries.
- Track delivered and remaining quantities separately.
- Customers may collect products themselves.
- Business delivery through its own transport is supported.
- Delivery charges are recorded separately and can vary by customer and order.
- Vehicle number and driver name are recorded when needed.
- Confirm physical dispatch before marking goods as delivered.
- Orders may be cancelled after production starts.
- Cancelled orders retain history.
- Customer advances before delivery are recorded.
- Show pending orders and delivery status.
- Daily, weekly, monthly and yearly order and delivery reports.

## 6. Suppliers and purchases

- Add suppliers whenever needed.
- Supplier details: name, phone number, address and contact person.
- One supplier may provide multiple raw materials depending on rates and other conditions.
- The same raw material may be purchased from different suppliers.
- Remember previous purchase prices.
- Compare supplier prices.
- Create purchases before material physically arrives.
- One purchase may arrive in multiple deliveries.
- Record actual received quantities.
- Stock increases only on physical receipt.
- User stated that receiving less than the purchased quantity is not expected in normal operations.
- Damaged or defective material can be replaced, although this is not expected in practice.
- Support cash and credit purchases.
- Record supplier advances.
- One supplier payment may cover multiple purchases depending on the purchases.
- One purchase may be paid through multiple payments.
- Show supplier outstanding balances.
- Record supplier payments separately from purchase records.
- Support supplier returns and credit notes.
- Record supplier discounts or price reductions after purchases.
- Track supplier credit limits.
- Support cash, bank transfer and cheque payments.
- Include transport and unloading costs as separate expenses.
- Purchase machinery, moulds, spare parts, fuel, oil and maintenance materials.
- Track machinery, moulds and equipment separately from ordinary inventory materials.
- Daily, weekly, monthly and yearly purchasing reports.
- Supplier-wise purchase and payment reports.

## 7. Expenses

- Many expense categories are expected.
- Add new categories whenever needed.
- Link every expense to its relevant location.
- HO pays business expenses.
- One expense can be divided between multiple units.
- Cash and bank payments are supported.
- Electricity, gas, water and telephone are separate expense categories.
- Record fuel, vehicle maintenance, labour wages and daily worker payments.
- Track worker advances individually.
- Receipts and bill photographs are optional.
- Only Munir Ahmed can edit saved expenses.
- Expense cancellation requires a reason and retains history.
- One payment may cover multiple expense records depending on the expenses.
- Daily, weekly, monthly and yearly expense reports.
- Separate reports for each location and combined business.
- Cash-in-hand balances for HO and each manufacturing unit.
- Separately record owner withdrawals, deposits, loans and bank-to-bank transfers.
- Track money collected at units but not yet deposited into the HO bank.
- Sensitive transactions require owner PIN.

## 8. Accounts and financial management

- Multiple bank accounts are supported.
- Record bank account names and opening balances when needed.
- Maintain separate cash and bank balances for HO, JC, PH and PL.
- Record who entered every financial transaction.
- Maintain a complete history of edited and cancelled financial records.
- Munir Ahmed alone approves sensitive financial changes using the owner PIN.
- Show total business profit and loss.
- Provide daily, weekly, monthly and yearly profit/loss reports.
- Show customer and supplier outstanding amounts separately.
- Export financial reports to Excel and PDF.

### Production costing

Automatically calculate production costs using:

- Raw-material consumption and purchase prices.
- Labour.
- Electricity.
- Other production expenses.

Do not automatically calculate profit on each customer invoice.

## 9. Dashboard and reporting

Provide:

- Total sales.
- Total purchases.
- Total expenses.
- Customer outstanding balances.
- Supplier outstanding balances.
- Current stock value.
- Today's production separately for JC, PH and PL.
- Pending orders and deliveries.

Provide individual dashboards for each location and one combined business dashboard.

Allow custom date ranges when viewing reports.

Reports should support daily, weekly, monthly and yearly periods wherever specified.

## 10. Software interface and settings

- Responsive interface for mobile phones and computers.
- English interface.
- Pakistani Rupees (PKR).
- Date format DD-MM-YYYY.
- Automatic business-data backups.
- Quick search for customers, suppliers, products and transactions.
- Global search across the software.
- Notifications for low stock, pending orders and outstanding payments.
- Employees cannot change their own passwords.
- Only Munir Ahmed can change important software settings.

## 11. Audit history

Maintain a complete audit log showing who:

- Created a record.
- Edited a record.
- Cancelled a record.
- Approved a record.

Important records must preserve their history rather than being silently deleted.

## 12. Product and material flexibility

Products, raw materials and expense categories must be addable whenever needed.

The business expects many different sizes, shapes, colours, thicknesses and designs. The system must not depend on a fixed product catalogue.

The user answered no to requiring an individual measurement unit for every raw material. The existing cubic-feet requirement and the exact unit-handling approach need reconciliation during database design.

## 13. Important outstanding clarifications

These must be reviewed before final database approval:

1. Whether every invoice should display paid amount, remaining balance and payment status.
2. Supplier payment-method decision has been confirmed as cash, bank transfer and cheque.
3. The precise raw-material measurement-unit rules.
4. The distinction between inventory, consumables, machinery and capital equipment.
5. How production overheads such as electricity and labour are allocated to production.
6. The exact supplier credit-limit enforcement rules.
7. How automatic backups will be scheduled, retained and restored.
8. The detailed employee and owner permission matrix.

## 14. Implementation boundary

This document records business requirements. It does not authorize changing application code before the design review.

The next work should be:

1. Inspect the current GitHub branch and project documentation.
2. Compare existing requirements against this document.
3. Identify conflicting or outdated decisions.
4. Reconcile database tables, relationships and financial calculations.
5. Update the owner-facing documentation.
6. Present the final database design for approval.
7. Only then implement Phase 1 and run tests.

**Phase 2 remains outside the current implementation scope unless separately approved.**
