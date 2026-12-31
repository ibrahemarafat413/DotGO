# Dot Go — demo guide

## Open the app in Chrome (no Flutter needed)
Double-click `open_in_chrome.bat` in this folder (or "0 Open Dot Go in Chrome" on the Desktop).
It serves the built web app from `web_build/` at http://localhost:5050. Keep the window open.

## Run on an Android phone or emulator
Open this folder in Android Studio, click "Pub get", pick a device, press Run.

## Demo accounts (test data in the dotgo-d9994 Firebase project)
| Role      | Email                     | Password        |
|-----------|---------------------------|-----------------|
| Driver    | driver@dotgo-demo.com     | ask the team     |
| Passenger | passenger@dotgo-demo.com  | ask the team     |

The driver (Ahmed Khalil, Toyota Corolla JO-4521) has one completed trip,
University St. -> Abdali, rated 5 stars by the passenger (Sara Mohammed).

## Demo script
1. Log in as the driver, tap "Post a trip", choose two areas, post.
2. Log out, log in as the passenger, search the same two areas on Home, open the trip, "Request ride".
3. Log in as the driver: the request is on the dashboard. Accept it (the seat count drops).
4. Open the trip from Trips, "Start trip", then "End trip".
5. Log in as the passenger, open the trip from Requests, rate the driver.
6. Passenger home, "Drivers near me": allow location (or choose your area) to see the closest drivers.
   The driver needs an upcoming trip posted, otherwise the list is empty.
7. "Trips" tab: the trips table. Pick a day, tap Seats or JD to sort, then "My rides" / "My trips".
8. "Map" tab: tap a numbered area to see its trips, then tap a trip card to draw its road.
9. Allow location on the "Map" tab: the blue dot is you, live. Drag the map to stop following, tap the target button to follow again.
10. In "Post a trip" or the search, choose "My current location" or "Pin on the map" instead of an area.
11. "Request ride" asks for a pickup point and a message. After "Accept", both sides get Call and WhatsApp, and the driver gets Directions.
A trip can be started from one hour before its departure time, and one driver's trips must be 30 minutes apart.

## Firebase
Rules: `firestore.rules` (paste into Firestore > Rules > Publish). No indexes are needed.
