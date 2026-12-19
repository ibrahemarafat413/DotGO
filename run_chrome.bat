@echo off
set "FL=flutter"
if exist "C:\src\flutter\bin\flutter.bat" set "FL=C:\src\flutter\bin\flutter.bat"
if exist "C:\src\flutter\flutter\bin\flutter.bat" set "FL=C:\src\flutter\flutter\bin\flutter.bat"
cd /d "%~dp0"
echo Using %FL%
call "%FL%" --version
echo Starting Dot Go in Chrome. The first start takes a few minutes...
call "%FL%" pub get
call "%FL%" run -d chrome --web-port 5000
pause
