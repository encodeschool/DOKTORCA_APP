# Pharmacy catalog sync

The catalog is stored separately from map locations:

- `pharmacy_catalog_products` keeps source-specific product identifiers.
- `pharmacy_catalog_pharmacies` stores the source pharmacy and its published hours/address.
- `pharmacy_catalog_offers` stores the latest observed price and source URL.
- `pharmacy_catalog_sync_state` exposes the last sync result.

The Oson Apteka adapter reads the public `/popular-products` listing and imports
its visible starting prices. With authorized API access configured, it also uses
Oson Apteka's product search and `/_browse/product-list` endpoint to sync
pharmacy-specific offers and perform live searches. It checks at most 20 popular
products per scheduled run and does not crawl the full catalog. The local Docker
Compose stack enables it by default; set
`OSON_APTEKA_SYNC_ENABLED=false` to disable it. Direct application and production
configuration keep it off unless explicitly enabled. The default schedule is
every six hours. Set `OSON_APTEKA_MAX_PRODUCTS` and
`PHARMACY_CATALOG_SYNC_INTERVAL` to tune it. `OSON_APTEKA_AUTHORIZATION` and
`OSON_APTEKA_COOKIE` are optional environment variables for vendor-approved
access; keep their values in an ignored `.env` file and never commit them. The
browse endpoint returns 401 without authorized access, so anonymous sync imports
public starting prices only.

The offer API is `GET /api/v1/pharmacy-catalog?query=...&placeId=...`; only offers
updated by Oson Apteka within the last seven days are returned. Public starting
prices are returned separately from pharmacy-specific offers.
`GET /api/v1/pharmacy-catalog/sync-status`
reports importer status. A source pharmacy is associated with an existing
`places` record only when pharmacy name and address both match exactly; unmatched
records remain independently addressable instead of being assigned to a nearby
but potentially incorrect place.

Arzon Apteka is not polled. Its public catalog page does not render product
records in the server response, and its `robots.txt` disallows `/api/`. A
vendor-approved API or data export is required before implementing a compliant
Arzon adapter; the importer must not call that blocked path.
