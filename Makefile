
IMAGE := spark-lab:4.3.0
NETWORK := spark-network
CLIENT := spark-client

MASTER := spark-master
WORKER_1 := spark-worker-1
WORKER_2 := spark-worker-2

APP ?= applications/main.py

.PHONY: build network up down status logs-master logs-worker-1 logs-worker-2 clean submit

## Build the custom Spark image
build:
	docker build -t $(IMAGE) -f docker/spark/Dockerfile .

## Create the Docker network if it doesn't exist
network:
	@docker network inspect $(NETWORK) >/dev/null 2>&1 || \
		docker network create $(NETWORK)

## Start the Spark cluster
up: network
	@if [ "$$(docker inspect -f '{{.State.Running}}' $(MASTER) 2>/dev/null)" = "true" ]; then \
		echo "$(MASTER) is already running"; \
	elif docker container inspect $(MASTER) >/dev/null 2>&1; then \
		docker start $(MASTER); \
	else \
		docker run -d \
			--name $(MASTER) \
			--network $(NETWORK) \
			-p 7077:7077 \
			-p 8080:8080 \
			-e SPARK_MASTER_HOST=$(MASTER) \
			$(IMAGE) \
			spark-class org.apache.spark.deploy.master.Master \
				--host $(MASTER) \
				--port 7077 \
				--webui-port 8080; \
	fi
	@if [ "$$(docker inspect -f '{{.State.Running}}' $(WORKER_1) 2>/dev/null)" = "true" ]; then \
		echo "$(WORKER_1) is already running"; \
	elif docker container inspect $(WORKER_1) >/dev/null 2>&1; then \
		docker start $(WORKER_1); \
	else \
		docker run -d \
			--name $(WORKER_1) \
			--network $(NETWORK) \
			-p 8081:8081 \
			-e SPARK_WORKER_CORES=2 \
			-e SPARK_WORKER_MEMORY=2g \
			$(IMAGE) \
			spark-class org.apache.spark.deploy.worker.Worker \
				--webui-port 8081 \
				spark://$(MASTER):7077; \
	fi
	@if [ "$$(docker inspect -f '{{.State.Running}}' $(WORKER_2) 2>/dev/null)" = "true" ]; then \
		echo "$(WORKER_2) is already running"; \
	elif docker container inspect $(WORKER_2) >/dev/null 2>&1; then \
		docker start $(WORKER_2); \
	else \
		docker run -d \
			--name $(WORKER_2) \
			--network $(NETWORK) \
			-p 8082:8081 \
			-e SPARK_WORKER_CORES=2 \
			-e SPARK_WORKER_MEMORY=2g \
			$(IMAGE) \
			spark-class org.apache.spark.deploy.worker.Worker \
				--webui-port 8081 \
				spark://$(MASTER):7077; \
	fi

## Stop and remove cluster containers
down:
	docker rm -f $(WORKER_2) $(WORKER_1) $(MASTER) 2>/dev/null || true

## Show container status
status:
	docker ps -a --filter name=spark-master --filter name=spark-worker

## View logs
logs-master:
	docker logs -f $(MASTER)

logs-worker-1:
	docker logs -f $(WORKER_1)

logs-worker-2:
	docker logs -f $(WORKER_2)

## Remove containers and Docker network
clean: down
	docker network rm $(NETWORK) 2>/dev/null || true

## Submit a PySpark application to the Spark cluster
submit: package
	docker run --rm \
		--name $(CLIENT) \
		--network $(NETWORK) \
		-v "$(PWD)":/workspace \
		-w /workspace \
		$(IMAGE) \
		spark-submit \
			--master spark://$(MASTER):7077 \
			--deploy-mode client \
			--conf spark.driver.host=$(CLIENT) \
			--conf spark.driver.bindAddress=0.0.0.0 \
			--py-files /workspace/applications.zip \
			$(APP)

## Package application modules for Spark distribution
package:
	rm -f applications.zip
	zip -r applications.zip applications \
		-x "*/__pycache__/*" "*.pyc"