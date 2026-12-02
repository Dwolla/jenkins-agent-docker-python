ARG CORE_TAG

FROM dwolla/jenkins-agent-core:${CORE_TAG}
LABEL maintainer="Dwolla Dev <dev+jenkins-agent-core@dwolla.com>"
LABEL org.label-schema.vcs-url="https://github.com/Dwolla/jenkins-agent-docker-python"

USER root

RUN set -ex && \
    apt-get update -y && \
    apt-get upgrade -y && \
    apt-get install git -y && \
    apt-get install -y \
        build-essential \
        libssl-dev \
        zlib1g-dev \
        libbz2-dev \
        libreadline-dev \
        libsqlite3-dev \
        libffi-dev \
        liblzma-dev \
        default-libmysqlclient-dev

# Install xmlsec C library dependencies. This needs the build script to be copied into
# the container and run as root. THIS IS TEMPORARY AND CAN BE REMOVED ONCE THESE
# PACKAGES ARE UPDATED IN LINUX AND/OR THE JENKINS IMAGE.
ARG TARGETPLATFORM
COPY scripts/build_xmlsec_3_7.sh /tmp/build_xmlsec.sh
# These only run for Linux architectures.
RUN if [ "$TARGETPLATFORM" = "linux/amd64" ] || [ "$TARGETPLATFORM" = "linux/arm64" ]; then \
    chmod +x /tmp/build_xmlsec.sh && /tmp/build_xmlsec.sh; \
    fi

RUN chown -R jenkins ${JENKINS_HOME}

ENV PYENV_ROOT $JENKINS_HOME/.pyenv
ENV PATH $PYENV_ROOT/bin:$PATH

RUN curl https://pyenv.run | bash && \
    eval "$(pyenv init --path)" && \
    echo 'eval "$(pyenv virtualenv-init -)"' >> "${JENKINS_HOME}/.bashrc"

RUN chown -R jenkins:jenkins "${JENKINS_HOME}/.pyenv"

USER jenkins

RUN pyenv install 3.11

RUN pyenv global 3.11

# Builds get Java 17 as JAVA_HOME, the Java these jobs had before the core image moved to Java 21.
# Spark before 3.5 (pyspark) and other JVM tools some builds run don't start on Java 21. The agent
# itself still runs on the core image's Java 21, through JENKINS_JAVA_BIN.
COPY --from=eclipse-temurin:17-jdk@sha256:7a0b2bc7e1372bb05ee361fb79e8a9e822df47343b8716253b3bbaa75060653e /opt/java/openjdk /opt/java/build-jdk
ENV JAVA_HOME=/opt/java/build-jdk

# Prepend shims so `python3` / `pip` use pyenv (not Debian /usr/bin/python3).
ENV PATH $PYENV_ROOT/shims:$PYENV_ROOT/bin:${JAVA_HOME}/bin:$PATH
