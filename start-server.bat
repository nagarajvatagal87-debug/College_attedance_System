@echo off
title Attendance System Server
cd /d "%~dp0tomcat\apache-tomcat-9.0.98\bin"
call startup.bat
echo ========================================================
echo Tomcat server started!
echo Open your browser and visit: http://localhost:8085/
echo ========================================================
pause
