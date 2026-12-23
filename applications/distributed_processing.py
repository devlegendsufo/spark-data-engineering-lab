
import socket

from pyspark.sql import SparkSession


def inspect_partition(partition_id, rows):
    hostname = socket.gethostname()
    record_count = sum(1 for _ in rows)

    yield {
        "partition_id": partition_id,
        "hostname": hostname,
        "records_processed": record_count,
    }


def main():
    spark = (
        SparkSession.builder
        .appName("DistributedProcessing")
        .getOrCreate()
    )

    # Generate distributed data
    numbers = spark.range(
        start=0,
        end=10_000_000,
        step=1,
        numPartitions=8
    )

    print(f"Number of partitions: {numbers.rdd.getNumPartitions()}")

    print("\nInitial physical plan:")
    numbers.explain(mode="formatted")

    print(f"Total records: {numbers.count()}")

    # Introduce a shuffle through groupBy
    grouped = (
        numbers
        .withColumn("group_id", numbers.id % 4)
        .groupBy("group_id")
        .count()
    )

    print("\nGrouped physical plan:")
    grouped.explain(mode="formatted")

    print("\nGrouped results:")
    grouped.show()

    # Inspect partition execution
    execution_report = (
        numbers.rdd
        .mapPartitionsWithIndex(inspect_partition)
        .collect()
    )

    print("\nPartition execution report:")

    for partition in execution_report:
        print(partition)

    spark.stop()


if __name__ == "__main__":
    main()
