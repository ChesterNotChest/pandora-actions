FROM python:3.12-slim
RUN pip install --no-cache-dir locust==2.37.14 pymysql==1.1.2 bcrypt==4.3.0 cryptography
WORKDIR /perf
