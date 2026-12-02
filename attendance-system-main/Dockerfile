# Production Tomcat 9 + JDK 17 container with compiled Java Servlets & JSPs
FROM tomcat:9-jdk17-temurin

# Remove default ROOT web application
RUN rm -rf /usr/local/tomcat/webapps/ROOT

# Copy JSP frontend, WEB-INF libraries, and static assets
COPY ./web /usr/local/tomcat/webapps/ROOT/

# Copy Java sources and compile Servlets + helpers directly into WEB-INF/classes
COPY ./src/java /tmp/src_java
RUN mkdir -p /usr/local/tomcat/webapps/ROOT/WEB-INF/classes && \
    find /tmp/src_java -name "*.java" > /tmp/sources.txt && \
    javac --release 17 -encoding UTF-8 \
      -cp "/usr/local/tomcat/lib/servlet-api.jar:/usr/local/tomcat/webapps/ROOT/WEB-INF/lib/*" \
      -d /usr/local/tomcat/webapps/ROOT/WEB-INF/classes @/tmp/sources.txt && \
    rm -rf /tmp/src_java /tmp/sources.txt

# Expose default port (also adapts to cloud-injected $PORT at runtime)
EXPOSE 8080

CMD ["sh", "-c", "sed -i \"s/port=\\\"8080\\\"/port=\\\"${PORT:-8080}\\\"/g\" /usr/local/tomcat/conf/server.xml && catalina.sh run"]
