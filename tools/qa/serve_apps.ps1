# Static SPA serving for the Batch 4 browser pass (release builds).
# Detached: Start-Process powershell -File tools/qa/serve_apps.ps1
Start-Process python -ArgumentList 'tools/qa/serve_spa.py','client/apps/workshop_admin_app/build/web','8146' -WindowStyle Hidden -WorkingDirectory E:\syed_moiz_ali\bitlogix\truereport
Start-Process python -ArgumentList 'tools/qa/serve_spa.py','client/apps/platform_admin_app/build/web','8147' -WindowStyle Hidden -WorkingDirectory E:\syed_moiz_ali\bitlogix\truereport
Start-Process python -ArgumentList 'tools/qa/serve_spa.py','client/apps/technician_app/build/web','8145' -WindowStyle Hidden -WorkingDirectory E:\syed_moiz_ali\bitlogix\truereport
