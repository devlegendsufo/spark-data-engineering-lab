from pyspark.sql import SparkSession


def main():
    spark = (
        SparkSession.builder
        .appName("HelloSpark")
        .master("local[*]")
        .getOrCreate()
    )

    # spark.sparkContext.setLogLevel("ERROR")

    numbers = spark.range(1, 6)

    numbers.show()

    print(f"Total records: {numbers.count()}")

    spark.stop()


if __name__ == "__main__":
    main()