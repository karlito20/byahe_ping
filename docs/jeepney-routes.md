# Davao jeepney route reference data

The application bundles `assets/routes/davao_jeepney_network.geojson` from
[lugarph/lugar-ph-routes](https://github.com/lugarph/lugar-ph-routes). The
dataset is licensed under ODbL 1.0; individual database contents carry the
Database Contents License. OpenStreetMap contributors are attributed at
<https://www.openstreetmap.org/copyright>.

The dataset currently contains eight Davao LineString route geometries. Most
are inferred reference paths, and they may not represent verified service,
current operating conditions, temporary detours, or every jeepney route in
Davao. The app displays only the routes present in the bundled data and does
not replace missing route geometry with an OpenRouteService driving route.
Where the dataset cannot establish the travel direction, commuters must
explicitly choose the listed geometry direction or its reverse.

The source dataset remains local to the application. Saved routes persist only
the commuter's selected route section and route identifier, not a copy of the
full dataset.
