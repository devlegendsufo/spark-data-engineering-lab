import socket

def inspect_partition(partition_id, rows):
    hostname = socket.gethostname()
    record_count = sum(1 for _ in rows)

    yield {
        "partition_id": partition_id,
        "hostname": hostname,
        "records_processed": record_count,
    }


def run(spark):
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

    execution_report = (
        numbers.rdd
        .mapPartitionsWithIndex(inspect_partition)
        .collect()
    )

    print("\nPartition execution report:")

    for partition in execution_report:
        print(partition)
