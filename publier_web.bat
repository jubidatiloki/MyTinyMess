@echo off
rem Met la version web en ligne (Firebase Hosting, projet my-tiny-mess-app) :
rem   https://my-tiny-mess-app.web.app
rem Sur iPhone : ouvrir l'adresse dans Safari, puis Partager >
rem "Sur l'ecran d'accueil". Il faut etre connecte (firebase login).
rem Un argument quelconque = pas de pause finale.
chcp 65001 >nul
cd /d "%~dp0"
where flutter >nul 2>nul || set "PATH=C:\Users\benja\Documents\flutter\bin;%PATH%"

echo --- Construction de la version web ---
call flutter build web --release --no-web-resources-cdn --pwa-strategy=none || goto erreur

echo --- Envoi sur Firebase Hosting ---
call firebase deploy --only hosting --project my-tiny-mess-app || goto erreur

echo.
echo [OK] En ligne : https://my-tiny-mess-app.web.app
if "%~1"=="" pause
exit /b 0

:erreur
echo.
echo [ECHEC] La version web n'a pas ete publiee (voir les messages ci-dessus).
if "%~1"=="" pause
exit /b 1
