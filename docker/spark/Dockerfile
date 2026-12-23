FROM eclipse-temurin:21-jdk-noble

ARG SPARK_VERSION=4.3.0
ENV SPARK_HOME=/opt/spark
ENV PATH="${SPARK_HOME}/bin:${SPARK_HOME}/sbin:${PATH}"

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        python3.12 \
        python3.12-venv \
        python3-pip \
        curl \
        tar && \
    rm -rf /var/lib/apt/lists/*

ENV PYSPARK_PYTHON=python3.12
ENV PYSPARK_DRIVER_PYTHON=python3.12
ENV PYTHONUNBUFFERED=1
ENV SPARK_NO_DAEMONIZE=1

RUN curl -fL \
    https://downloads.apache.org/spark/spark-${SPARK_VERSION}/spark-${SPARK_VERSION}-bin-hadoop3.tgz \
    -o /tmp/spark.tgz && \
    tar -xzf /tmp/spark.tgz -C /opt && \
    mv /opt/spark-${SPARK_VERSION}-bin-hadoop3 ${SPARK_HOME} && \
    rm /tmp/spark.tgz

COPY config/log4j2.properties /opt/spark/conf/log4j2.properties