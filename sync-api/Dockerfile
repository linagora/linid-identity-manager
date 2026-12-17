FROM maven:3.9.16-eclipse-temurin-25 AS build
WORKDIR /app
COPY pom.xml .
COPY src ./src
# CI supplies credentials as a BuildKit secret; local builds use Maven Central.
RUN --mount=type=secret,id=maven_settings \
    if [ -f /run/secrets/maven_settings ]; then \
      mvn -B -s /run/secrets/maven_settings clean package -DskipTests; \
    else \
      mvn -B clean package -DskipTests; \
    fi

FROM eclipse-temurin:25-jre
# Only java runs here: the pebble service manager and the shadow-utils account tools shipped by the Ubuntu base image
# are removed
RUN apt-get update && apt-get upgrade -y \
    && apt-get purge -y --allow-remove-essential login passwd login.defs \
    && rm -rf /var/lib/apt/lists/* /usr/bin/pebble
WORKDIR /app
COPY --from=build /app/target/*.jar linid-identity-manager-sync-api.jar
EXPOSE 8443
ENTRYPOINT ["java", "-jar", "linid-identity-manager-sync-api.jar"]
