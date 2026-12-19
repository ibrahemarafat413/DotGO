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
1. Log in as the driver, tap "Post a New Trip", choose two areas, post.
2. Log out, log in as the passenger, Search the same two areas, open the trip, "Request Ride".
3. Log in as the driver: the request is on the dashboard. Accept it (the seat count drops).
4. Open the trip from Trips, "Start trip", then "End trip".
5. Log in as the passenger, open the trip from Requests, rate the driver.
6. Passenger home, "Drivers near me": allow location (or choose your area) to see the closest drivers.
   The driver needs an upcoming trip posted, otherwise the list is empty.

## Firebase
Rules: `firestore.rules` (paste into Firestore > Rules > Publish). No indexes are needed.
