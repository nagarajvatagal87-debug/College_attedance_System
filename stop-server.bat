@echo off
title Stop Attendance System Server
cd /d "%~dp0tomcat\apache-tomcat-9.0.98\bin"
call shutdown.bat
echo Server stopped.
pause

