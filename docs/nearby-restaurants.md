# Nearby dish discovery prototype

Home video captions now include a button to find the featured dish nearby.
Uploaders must select a food from the 100-entry catalog before submitting a new
video. The app saves its stable `foodId`, canonical `dishName`, and category.
Firestore validates these against trusted `FoodCatalog` documents. Existing
videos use a small, deterministic list of dish names and aliases found in the
title/caption. Unknown dishes open an editable search field. This uses no AI.

The bottom sheet supports 15 km and 20 km radii and sorts matching menus by
straight-line distance using the Haversine formula. It lists every matching
restaurant from the demo dataset inside the selected radius. It does not claim
to list real businesses or driving distances.

All demo restaurant names, menus, prices and coordinates are fictional. Sixteen sample venues
are generated at fixed distances around the selected center. The 100 real food
names are assigned randomly to cuisine-compatible venues with a fixed seed, so
menus stay stable. Every catalog food has at least one sample venue within 20 km.
Samples at 18.6 km and 24 km demonstrate radius
filtering. The initial center is Kuala Lumpur and is labelled as a demo area.

Location is requested only after tapping **Use my location**. Denial, disabled
services and slow location lookups leave the demo available. Coordinates stay
in memory in the sheet and are not uploaded or saved to a user profile. The
sample venues move with the selected center, so actual-location mode remains a
clearly labelled simulation. Android uses coarse/fine permissions; iOS uses
when-in-use permission. Background tracking is not needed.

Tapping a restaurant opens its sample menu. Dishes have stable IDs and demo
prices, and can be added to the shared Home/Discover cart. A different restaurant
requires confirmation before replacing the cart. Home includes a cart shortcut.
Checkout supports simulated card and online-banking payment, records an order in
Firestore with `isDemo: true` and `paymentStatus: simulated`, and shows a receipt.
It never collects payment credentials or charges money. Demo orders are labelled
in order history. Real payment would need a provider and server-side verification.

Restaurant pages include fictional sample addresses, opening hours, and pickup/
delivery options. Checkout lets users choose pickup (no delivery fee) or delivery
(RM 2 sample fee), and stores that choice on the demo order. A local sample-photo
gallery shows images for Nasi lemak, Roti canai, Cendol and Char kuey teow when
those dishes are in the menu. Other dishes still use the existing illustrations.
Photo dialogs contain source and licence links; see `assets/photos/CREDITS.md`.

Cart items and quantities are saved to device preferences separately for each
Firebase user ID and restored at app launch. Current menu names/prices are used
when restoring. Unknown items and invalid entries are discarded. Every cart
change is queued for saving; clearing after checkout also clears the saved cart.
Uninstalling the app or clearing its storage can remove saved carts.

Admins can use **Preview Home feed** in their dashboard to try the feature.
Discover and nearby search use these same menus. A searchable picker supports
food names, aliases, and categories. Food selection is required during upload;
Home displays the approved video feed without a food-filter button.
Older uploads without a food ID remain in the unfiltered feed; they are not
silently assigned an unverified food tag.

Catalog source: `data/malaysian_foods.json`. After editing it, run
`node scripts/generate_food_catalog.cjs` and format the generated Dart file.
On a trusted workstation, `node functions/seed-food-catalog.js` publishes and
verifies the catalog with the existing Firebase CLI login. Seed it before
deploying the required-food upload rules. Deploy the food-filter index and wait
for it to become ready before installing the updated app.
The app must be rebuilt to include native location permissions and the plugin.

Replace `NearbyRestaurantsService.demoRestaurants` with verified restaurant
records or a server-backed provider for real listings; keep the restaurant/menu
matching and distance filtering. A restaurant's confirmed menu, rather than a
general cuisine category, should establish that it serves a dish. Google Places
or Maps is not called and no API key is needed for the prototype.
