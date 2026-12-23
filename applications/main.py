
from applications.session import get_spark_session
from applications.distributed_processing import run


def main():
    spark = get_spark_session("DistributedProcessing")

    try:
        run(spark)
    finally:
        spark.stop()


if __name__ == "__main__":
    main()
