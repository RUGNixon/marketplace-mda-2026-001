# Marketplace REST API & Supabase Endpoints

## Authentication (`/api/auth`)
- `POST /api/auth/register` — Register a `customer` or `supplier` (creates `public.users` + pending `supplier_profiles`).
- `POST /api/auth/login` — Authenticate and receive JWT + user + supplier profile.
- `GET /api/auth/me` — Fetch current authenticated profile.
- `PATCH /api/auth/me` — Update personal `full_name` and `phone_number`.
- `GET /api/auth/addresses` — List customer's saved delivery addresses.
- `POST /api/auth/addresses` — Save a new customer delivery address.
- `DELETE /api/auth/addresses/:id` — Delete a saved delivery address.

## Suppliers (`/api/suppliers`)
- `GET /api/suppliers/me` — Fetch own `supplier_profiles` record (`role = supplier`).
- `PATCH /api/suppliers/me` — Update own business profile (`business_name`, description, contacts, address, logo).
- `GET /api/suppliers/me/summary` — Fetch supplier product counts, incoming order count, and paid sales total.
- `GET /api/suppliers/admin` — Admin list of all suppliers (filterable by `status`).
- `PATCH /api/suppliers/admin/:id/status` — Admin approve, reject, or suspend supplier (`reason` required for reject/suspend).
- `GET /api/suppliers/:id` — Public approved supplier storefront profile, aggregate product rating summary, and all approved active products.

## Categories (`/api/categories`)
- `GET /api/categories` — List active categories.
- `POST /api/categories` — Admin create category.
- `PATCH /api/categories/:id` — Admin update category.
- `DELETE /api/categories/:id` — Admin delete category.

## Products (`/api/products`)
- `GET /api/products` — Public approved catalog (filterable by `category_id`, full-text `q`, and `sort=newest|price_asc|price_desc|rating_desc`; includes `rating_avg`, `rating_count`, and `rating_1_count..rating_5_count`).
- `GET /api/products/:id` — Public approved single product detail with images, supplier info, and star rating summary.
- `GET /api/products/:id/ratings` — List verified customer 1-to-5 star ratings & reviews for a product.
- `GET /api/products/:id/ratings/eligibility` — Check authenticated customer's Verified Purchase eligibility and existing vote.
- `POST /api/products/:id/ratings` — Submit or update authenticated customer's 1-to-5 star rating (`Verified Purchase` enforced; recomputes product frequency average).
- `DELETE /api/products/:id/ratings/me` — Remove authenticated customer's own rating on a product.
- `GET /api/products/supplier/me` — Supplier-isolated product list (all statuses + images).
- `POST /api/products/supplier/me` — Supplier create product (`status = pending`).
- `PATCH /api/products/supplier/me/:id` — Supplier update own product (can resubmit `rejected -> pending`).
- `PATCH /api/products/supplier/me/:id/stock` — Supplier update stock quantity.
- `DELETE /api/products/supplier/me/:id` — Supplier delete own product.
- `PATCH /api/products/admin/:id/moderation` — Admin approve, reject, or archive product.

## Shopping Cart (`/api/cart`)
- `GET /api/cart` — Fetch customer's cart, items, and subtotal.
- `POST /api/cart/items` — Add product or increment quantity in cart.
- `PATCH /api/cart/items/:itemId` — Update cart item quantity.
- `DELETE /api/cart/items/:itemId` — Remove item from cart.
- `DELETE /api/cart` — Clear customer's cart.

## Orders (`/api/orders`)
- `POST /api/orders/checkout` — Customer atomic checkout (`public.checkout_from_cart`), splitting cart into per-supplier `sub_orders`.
- `GET /api/orders/me` — Customer order history with per-supplier sub-orders and items.
- `POST /api/orders/me/:orderId/pay` — Initiate MTN MoMo or Airtel Money Collection Sandbox request-to-pay (`mtn_momo`, `airtel_money`, or `mock`).
- `GET /api/orders/me/:orderId/pay/status` — Poll MTN MoMo or Airtel Money Collection Sandbox payment status and sync order payment state.
- `POST /api/orders/me/:orderId/pay/simulate` — Sandbox-only helper (`MOMO_TARGET_ENVIRONMENT=sandbox` / `AIRTEL_ENV=sandbox`) to approve or decline an initiated sandbox payment test.
- Supabase Edge Function `POST /functions/v1/momo-collection-sandbox` — Authenticated (`verify_jwt: true`) MTN MoMo Collection Sandbox widget handler (`initiate`, `status`, `simulate_confirm`).
- Supabase Edge Function `POST /functions/v1/airtel-collection-sandbox` — Authenticated (`verify_jwt: true`) Airtel Money Collection Sandbox widget handler (`initiate`, `status`, `simulate_confirm`).
- `GET /api/orders/supplier/me` — Supplier-isolated `sub_orders` + `order_items` (never exposes other suppliers' items or parent `orders.total_amount`).
- `PATCH /api/orders/supplier/me/:subOrderId/status` — Supplier update own `sub_order` status, tracking number, or cancellation reason.
- `GET /api/orders/admin` — Admin view of all marketplace orders and sub-orders.

## Notifications (`/api/notifications`)
- `GET /api/notifications` — Authenticated user's notifications.
- `PATCH /api/notifications/:id/read` — Mark notification as read.

## Supabase RPCs Used Directly by Portals
- `public.register_supplier_profile(...)` — Creates `supplier_profiles` and promotes user from `customer` to `supplier`.
- `public.get_supplier_sub_orders()` — Returns isolated `sub_orders`, items, and delivery info for the authenticated supplier.
- `public.checkout_from_cart(...)` — Atomic checkout & stock deduction across suppliers.

