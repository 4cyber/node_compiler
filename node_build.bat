@echo off
setlocal

:: ---------------------------------------------------------
:: INIZIALIZZAZIONE VARIABILI
:: ---------------------------------------------------------
set "SOURCE_JS="
set "APP_NAME="
set "SHOW_HELP=0"

:: Variabili interne
set "BUNDLED_JS=temp_bundle.js"
set "BLOB_NAME=sea-prep.blob"
set "CONFIG_JSON=sea-config.json"

:: ---------------------------------------------------------
:: PARSING ARGOMENTI
:: ---------------------------------------------------------
:parse_args
if "%~1"=="" goto validate_args

if /i "%~1"=="-help" (
    set SHOW_HELP=1
    goto show_help
)
if /i "%~1"=="-h" (
    set SHOW_HELP=1
    goto show_help
)
if /i "%~1"=="-input" (
    set "SOURCE_JS=%~2"
    shift
    shift
    goto parse_args
)
if /i "%~1"=="-output" (
    set "APP_NAME=%~2"
    shift
    shift
    goto parse_args
)
:: Gestione argomenti sconosciuti
echo [ATTENZIONE] Argomento sconosciuto ignorato: %~1
shift
goto parse_args

:: ---------------------------------------------------------
:: VALIDAZIONE E HELP
:: ---------------------------------------------------------
:validate_args
if "%SHOW_HELP%"=="1" goto show_help

:: Controllo campo obbligatorio
if "%SOURCE_JS%"=="" (
    echo.
    echo [ERRORE] Parametro -input mancante.
    goto show_help
)

:: Controllo esistenza file input
if not exist "%SOURCE_JS%" (
    echo.
    echo [ERRORE] Il file di input "%SOURCE_JS%" non esiste.
    echo.
    exit /b 1
)

:: Auto-generazione nome output se mancante
if "%APP_NAME%"=="" (
    for %%F in ("%SOURCE_JS%") do set "APP_NAME=%%~nF.exe"
    echo [INFO] Nessun output specificato. Usando: %%~nF.exe
)

goto start_build

:: ---------------------------------------------------------
:: SCHERMATA HELP
:: ---------------------------------------------------------
:show_help
echo.
echo ========================================================
echo           NODE.JS EXE BUILDER (SEA WRAPPER)
echo ========================================================
echo.
echo Utilizzo:
echo   node_build.bat -input [file.js] [-output [nome.exe]]
echo.
echo Parametri:
echo   -input   [FILE]  : (Obbligatorio) Il file JavaScript principale.
echo   -output  [FILE]  : (Opzionale) Nome dell'eseguibile finale.
echo                      Se omesso, usa il nome dell'input + .exe
echo   -help            : Mostra questa guida.
echo.
echo Esempi:
echo   node_build.bat -input app.js
echo   node_build.bat -input index.js -output mio_tool.exe
echo.
exit /b 0

:: ---------------------------------------------------------
:: INIZIO PROCESSO DI BUILD
:: ---------------------------------------------------------
:start_build
echo.
echo ========================================================
echo  GENERAZIONE: %SOURCE_JS% --^> %APP_NAME%
echo ========================================================

:: 0. PULIZIA PREVENTIVA
if exist "%APP_NAME%" del "%APP_NAME%"

:: 1. BUNDLING
echo [1/5] Bundling (esbuild)...
call npx --yes esbuild "%SOURCE_JS%" --bundle --platform=node --target=node20 --outfile="%BUNDLED_JS%"
if not exist "%BUNDLED_JS%" goto failure

:: 2. CONFIG GENERATION
echo [2/5] Configurazione SEA...
(
echo {
echo   "main": "%BUNDLED_JS%",
echo   "output": "%BLOB_NAME%",
echo   "disableExperimentalSEAWarning": true,
echo   "useSnapshot": false,
echo   "useCodeCache": true
echo }
) > %CONFIG_JSON%

:: 3. BLOB GENERATION
echo [3/5] Generazione Blob...
call node --experimental-sea-config %CONFIG_JSON%
if %errorlevel% neq 0 goto failure

:: 4. PREPARAZIONE EXE
echo [4/5] Copia Node.exe base...
for /f "delims=" %%i in ('node -e "console.log(process.execPath)"') do set NODE_PATH=%%i
copy /Y "%NODE_PATH%" "%APP_NAME%" >nul
if not exist "%APP_NAME%" goto failure

:: 5. INIEZIONE
echo [5/5] Iniezione Codice (Postject)...
call npx --yes postject "%APP_NAME%" NODE_SEA_BLOB %BLOB_NAME% --sentinel-fuse NODE_SEA_FUSE_fce680ab2cc467b6e072b8b5df1996b2
if %errorlevel% neq 0 goto failure

:: 6. PULIZIA FINALE
echo [INFO] Pulizia file temporanei...
if exist %CONFIG_JSON% del %CONFIG_JSON%
if exist %BLOB_NAME% del %BLOB_NAME%
if exist %BUNDLED_JS% del %BUNDLED_JS%

goto success

:failure
echo.
echo [ERRORE] Processo fallito. Controlla i messaggi sopra.
exit /b 1

:success
echo.
echo ********************************************************
echo  COMPLETATO CON SUCCESSO: %APP_NAME%
echo ********************************************************
exit /b 0