
# Spark Data Engineering Lab

A hands-on learning project for building and operating a distributed Apache Spark environment with Docker. The focus is on understanding the platform and execution model behind Spark workloads—not simply running prebuilt scripts.

## Project objectives

- Build a custom Apache Spark Docker image.
- Run a Spark standalone cluster with one master and two workers.
- Submit PySpark applications to the cluster in client deploy mode.
- Organise application code into reusable Python modules.
- Inspect Spark physical execution plans and observe distributed processing across workers.
- Use a Makefile to make common build, cluster-management and submission tasks repeatable.

## Architecture

The local environment consists of four containers:

| Component | Container | Responsibility |
|---|---|---|
| Spark master | `spark-master` | Coordinates the standalone cluster and schedules applications |
| Spark worker | `spark-worker-1` | Provides executor resources |
| Spark worker | `spark-worker-2` | Provides executor resources |
| Spark client / driver | `spark-client` | Submits applications and coordinates execution |

The master exposes its RPC service on port `7077` and its web UI on port `8080`. Each worker advertises two cores and 2 GiB of memory. Their web UIs are mapped to host ports `8081` and `8082`.

All cluster containers communicate over the Docker network `spark-network`.

### High-level topology

```text
                         Local machine
                              |
                     Docker network
                      spark-network
                              |
          +-------------------+-------------------+
          |                   |                   |
    spark-master         spark-worker-1      spark-worker-2
      RPC: 7077             2 cores              2 cores
      UI: 8080              2 GiB                2 GiB
          |                   ^                   ^
          |                   |                   |
          +-------------------+-------------------+
                              |
                        spark-client
                      PySpark driver
```

The Spark client runs in client deploy mode. Its driver coordinates work while executors run on the worker nodes.

## Technology stack

- Apache Spark 4.3.0
- Java 21 (Eclipse Temurin)
- Python 3.12
- Docker
- Docker networking
- PySpark
- GNU Make

## Repository structure

```text
spark-data-engineering-lab/
├── applications/
│   ├── __init__.py
│   ├── main.py
│   ├── session.py
│   └── distributed_processing.py
├── config/
│   └── log4j2.properties
├── docker/
│   └── spark/
│       └── Dockerfile
├── infrastructure/
├── tests/
├── Makefile
└── README.md
```

### Application modules

- `applications/session.py` centralises SparkSession creation and shared Spark configuration.
- `applications/distributed_processing.py` contains the distributed processing workload and partition inspection logic.
- `applications/main.py` is the application entry point. It creates the Spark session, invokes the workload and stops the session.
- `applications/__init__.py` makes `applications` a Python package.

The Makefile packages the `applications` package into `applications.zip` before submission. Spark receives this archive through `--py-files`, allowing Python imports to resolve in the submitted application.

## Custom Spark image

The Dockerfile builds a Spark runtime from:

```dockerfile
FROM eclipse-temurin:21-jdk-noble
```

It installs Python 3.12 and the utilities required to download and extract the Apache Spark binary distribution. Spark is installed under `/opt/spark`.

The image also:

- Sets `SPARK_HOME`.
- Adds Spark `bin` and `sbin` directories to `PATH`.
- Configures the Python interpreter used by PySpark.
- Enables unbuffered Python output.
- Sets `SPARK_NO_DAEMONIZE=1` so Spark daemon scripts can run in the foreground when used.
- Copies the custom Log4j2 configuration into Spark's configuration directory to reduce routine Spark logging noise.

Build the image:

```bash
make build
```

The image tag used by this project is `spark-lab:4.3.0`.

## Getting started

### Prerequisites

- Docker Engine or a compatible Docker environment (OrbStack is used for local development).
- GNU Make.
- The repository cloned locally.

### Start the cluster

```bash
make up
```

This target creates the Docker network if necessary, then starts the master and both workers. It reuses existing containers where possible.

### Check container status

```bash
make status
```

### Open the Spark web UI

With the cluster running, open:

- Master UI: http://localhost:8080
- Worker 1 UI: http://localhost:8081
- Worker 2 UI: http://localhost:8082

The master UI shows registered workers, available resources and application status.

### Submit an application

The default application is `applications/main.py`:

```bash
make submit
```

To submit a different application:

```bash
make submit APP=applications/distributed_processing.py
```

The `submit` target packages the Python application modules and runs `spark-submit` in a client container attached to `spark-network`.

### View logs

```bash
make logs-master
make logs-worker-1
make logs-worker-2
```

### Stop and remove the cluster

```bash
make down
```

This removes the Spark master and worker containers.

To also remove the Docker network:

```bash
make clean
```

`make clean` removes the cluster containers and project network. It does not remove the built Docker image.

## Distributed processing experiment

The current workload creates a range of ten million records using eight input partitions:

```python
numbers = spark.range(
    start=0,
    end=10_000_000,
    step=1,
    numPartitions=8
)
```

It then:

1. Counts the records.
2. Groups records using `id % 4`.
3. Aggregates the count for each group.
4. Prints the formatted physical execution plan.
5. Reports the hostname and record count processed by each input partition.

The expected aggregate result is four groups, each containing 2,500,000 records.

### Observing distributed execution

The partition inspection uses `mapPartitionsWithIndex` to execute a function once per partition. The function reports the partition ID, executor hostname and number of records processed.

This provides a practical way to observe that tasks are being executed by different worker containers. Task placement can vary between runs; an exact four-partition split per worker is not guaranteed.

## Understanding the shuffle

The grouping operation introduces an exchange in the physical execution plan:

```text
HashAggregate
+- Exchange
   +- HashAggregate
      +- Project
         +- Range
```

The first aggregation performs partial aggregation before the shuffle. The `Exchange` redistributes intermediate aggregation results according to the grouping key. The final aggregation combines those partial results.

The plan also showed `hashpartitioning(group_id, 200)` when Spark's default shuffle partition setting was in use.

The session configuration can be adjusted through `applications/session.py`:

```python
.config("spark.sql.shuffle.partitions", "8")
```

This setting controls the number of shuffle partitions; it is separate from the number of input partitions used by `spark.range`.

## Makefile commands

| Command | Purpose |
|---|---|
| `make build` | Build the custom Spark image |
| `make network` | Create the Docker network if it does not exist |
| `make up` | Start the Spark master and two workers |
| `make status` | Show Spark container status |
| `make submit` | Package and submit the default application |
| `make submit APP=applications/distributed_processing.py` | Submit a specified application |
| `make logs-master` | Follow master logs |
| `make logs-worker-1` | Follow worker 1 logs |
| `make logs-worker-2` | Follow worker 2 logs |
| `make down` | Remove the cluster containers |
| `make clean` | Remove cluster containers and Docker network |

## Current scope and future work

This repository currently focuses on the local Spark runtime and standalone cluster. It is a foundation for further experiments.

Potential next steps include:

- More deliberate Spark resource and shuffle configuration experiments.
- Reading and writing data using Parquet and Delta Lake.
- Integrating object storage such as MinIO locally.
- Adding a relational source such as PostgreSQL.
- Introducing orchestration and monitoring components.
- Rebuilding and provisioning the platform on AWS with Terraform in a separate infrastructure-focused project.

AWS deployment and end-to-end data pipeline work are not part of the current implementation.

## Learning approach

The project is being developed incrementally. The goal is to understand the role of each Dockerfile instruction, Spark process, configuration setting and infrastructure component, and to verify behaviour through application output and the Spark UI.
