// ═══════════════════════════════════════════════════════════════
// Pandora Actions 流水线
//
// 结构：构建客户端 → 测试并打包服务端 → 部署 → 验证
//
// ⚠️ 阶段顺序不可调换
//    客户端产物必须在服务端打包【之前】拷贝进资源目录。
//    顺序反了 jar 里会缺少管理端页面 —— 而应用仍能正常启动，
//    只在访问 /admins 时才失败。这类失败极难定位。
//    本项目已踩过一次同类问题（产物曾被放到错误的资源根目录）。
//
// 凭据处理
//    本文件提交进版本库，因此【不含任何凭据】，只有凭据标识符。
//    实际值由平台的凭据管理提供，日志中自动脱敏。
//    环境相关的值集中在 environment 块，改这些不必动流程。
//
// 见 openspec/specs/procedure--ci-pipeline/spec.md
// ═══════════════════════════════════════════════════════════════

pipeline {
    agent any

    environment {
        // 与提交的锁文件及 dev 流水线保持同一依赖源。
        PUB_HOSTED_URL = 'https://pub.flutter-io.cn'
        FLUTTER_STORAGE_BASE_URL = 'https://storage.googleapis.com'

        // ── 环境相关的值：集中在此，流程中只引用变量 ──
        DEPLOY_HOST  = '8.153.105.132'
        DEPLOY_USER  = 'root'
        DEPLOY_DIR   = '/opt/pandora'
        APP_PORT     = '8080'
        APP_MEMORY   = '768m'          // 部署目标 1.7GB，与数据库容器共享
        IMAGE_NAME   = 'pandora-server'
        DOCKER_NET   = 'pandora-net'
        DB_CONTAINER = 'pandora-mysql' // 应用经容器名访问数据库，不走宿主机端口
        // 1.0.0 使用独立新库；prototype 的 pandora 库及备份保留。
        DB_NAME      = 'pandora_1_0_0'
        // OSS Bucket、Region、Endpoint、前缀与角色全部来自部署环境 /opt/pandora/ai.env。
        // 本文件只传变量名，不写实际位置、角色名或凭证。
        OSS_NO_PROXY = '100.100.100.200,localhost,127.0.0.1,.aliyuncs.com'
    }

    options {
        timestamps()
        // 部署不可并发：两个构建同时跑会互相覆盖容器
        disableConcurrentBuilds()
        buildDiscarder(logRotator(numToKeepStr: '20'))
    }

    stages {

        stage('质量检查') {
            steps {
                sh 'npm exec --yes --package=@fission-ai/openspec@1.14.1 -- python3 scripts/ci/run_checks.py specs'
                sh 'python3 -m venv .cache/web-font-venv'
                sh '.cache/web-font-venv/bin/python -m pip install -r scripts/web-font-requirements.txt -r pandora_server/scripts/legacy-affiliation-requirements.txt'
                sh '.cache/web-font-venv/bin/python scripts/ci/run_checks.py infrastructure'
                sh 'python3 scripts/ci/run_checks.py frontend'
            }
        }

        stage('构建客户端') {
            steps {
                echo '构建管理端 Web 产物并拷贝进服务端资源目录'
                // 脚本内含自包含约束的校验：CanvasKit 本地化 + 中文字体内嵌。
                // 任一不满足即失败，避免产出在内网不可用的产物。
                sh '.cache/web-font-venv/bin/python scripts/ci/run_checks.py frontend-build'
            }
        }

        stage('测试并打包服务端') {
            steps {
                // Reuse the verified dev-only MySQL test environment, but on a
                // separate local port and isolated formal schema.  The helper
                // owns the tunnel lifecycle and exits through a trap.
                sshagent(credentials: ['pandora-dev-deploy-key']) {
                    withCredentials([string(
                        credentialsId: 'pandora-dev-ci-environment',
                        variable: 'PANDORA_CI_ENV')]) {
                        sh '''
                            set -eu
                            # The OCR runtime package is assembled once on the
                            # build side with fixed checksums; the test and
                            # deploy stages consume the same archive.
                            bash deploy/prepare-wechat-ocr-runtime.sh .cache/wechat-ocr/wechat-ocr-runtime.tar.gz
                            runtime_archive="$WORKSPACE/.cache/wechat-ocr/wechat-ocr-runtime.tar.gz"
                            test -s "$runtime_archive"
                            test -s "$runtime_archive.sha256"
                            (cd "$(dirname "$runtime_archive")" && sha256sum -c "$(basename "$runtime_archive").sha256")
                            test -n "${SSH_AUTH_SOCK:-}"
                            socket_dir=$(dirname "$SSH_AUTH_SOCK")
                            mkdir -p /root/.m2
                            container_name="ci-backend-test-${BUILD_NUMBER:-local}-$$"
                            cleanup() {
                                docker rm -f "$container_name" >/dev/null 2>&1 || true
                            }
                            trap cleanup EXIT
                            docker run --rm --init --name "$container_name" \
                                --network host \
                                -v "$WORKSPACE:$WORKSPACE" -w "$WORKSPACE" \
                                -v "$runtime_archive:/tmp/wechat-ocr-runtime.tar.gz:ro" \
                                -v /root/.m2:/root/.m2 \
                                -v /root/.ssh:/root/.ssh:ro \
                                -v "$socket_dir:$socket_dir" \
                                -e SSH_AUTH_SOCK="$SSH_AUTH_SOCK" \
                                -e PANDORA_CI_ENV \
                                -e WORKSPACE="$WORKSPACE" \
                                -e LD_LIBRARY_PATH=/opt/wechat \
                                eclipse-temurin:21-jdk-noble@sha256:556d626dddad01c657e16f8b7f65f0bfec64fb499dbf85278ef3a29ab05f3a9a \
                                bash -lc '
                                    set -eu
                                    apt-get update
                                    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
                                        libglib2.0-0t64 \
                                        python3 \
                                        python3-pymysql \
                                        python3-cryptography \
                                        openssh-client \
                                        ca-certificates \
                                        curl \
                                        unzip
                                    rm -rf /var/lib/apt/lists/*
                                    ln -sf /usr/bin/python3 /usr/local/bin/python
                                    tar -xzf /tmp/wechat-ocr-runtime.tar.gz -C /
                                    test -x /opt/wechat/wxocr
                                    export PYTHON=python3
                                    bash scripts/ci/run_backend_with_mysql_tunnel.sh
                                '
                            mkdir -p pandora_server/target
                            cp "$runtime_archive" "$runtime_archive.sha256" pandora_server/target/
                        '''
                    }
                }
            }
        }

        stage('部署') {
            steps {
                // 秘密①：SSH 私钥 —— 由平台注入到 ssh-agent
                sshagent(credentials: ['ecs-deploy-key']) {
                    // 秘密②：数据库口令 —— 注入为环境变量，日志中脱敏
                    withCredentials([string(
                        credentialsId: 'pandora-db-password',
                        variable: 'DB_PASSWORD')]) {
                        // ⚠️ 内联 sh 块跑在 /bin/sh 下 —— Debian 上是 dash，
                        //    而 dash 不支持 `set -o pipefail`，写了会直接报
                        //      set: Illegal option -o pipefail   (exit 2)
                        //    仓库里的 .sh 脚本走 bash shebang 不受影响，只有这里要避开。
                        sh '''
                            set -eu

                            # ── 传输产物 ──
                            # 只允许一个当前版本 jar；远端先放入本构建专属 staging，
                            # 完整上传后再替换 target，避免旧 jar 与新 jar 并存导致
                            # Dockerfile 的 COPY server-*.jar 冲突。
                            set -- pandora_server/target/server-*.jar
                            if [ "$#" -ne 1 ] || [ ! -s "$1" ]; then
                                echo "Expected exactly one packaged server jar; found $#: $*"
                                exit 1
                            fi
                            server_jar="$1"
                            server_name=$(basename "$server_jar")
                            runtime_name=wechat-ocr-runtime.tar.gz
                            runtime_archive="pandora_server/target/$runtime_name"
                            runtime_sha_file="$runtime_archive.sha256"
                            if [ ! -s "$runtime_archive" ] || [ ! -s "$runtime_sha_file" ]; then
                                echo "Missing packaged WeChat OCR runtime archive or checksum: $runtime_archive"
                                exit 1
                            fi
                            (cd pandora_server/target && sha256sum -c "$runtime_name.sha256")
                            runtime_sha=$(awk 'NR == 1 { print $1 }' "$runtime_sha_file")
                            stage_dir="$DEPLOY_DIR/.deploy-staging-$BUILD_NUMBER"

                            ssh -o StrictHostKeyChecking=accept-new \
                                "$DEPLOY_USER@$DEPLOY_HOST" \
                                "rm -rf '$stage_dir' && mkdir -p '$stage_dir'"

                            scp "$server_jar" "$runtime_archive" "$runtime_sha_file" \
                                "$DEPLOY_USER@$DEPLOY_HOST:$stage_dir/"
                            ssh "$DEPLOY_USER@$DEPLOY_HOST" "mkdir -p '$DEPLOY_DIR/organization-migration'"
                            scp pandora_server/scripts/legacy-affiliation-preflight.py pandora_server/scripts/legacy-affiliation-requirements.txt \
                                "$DEPLOY_USER@$DEPLOY_HOST:$DEPLOY_DIR/organization-migration/"
                            scp Dockerfile .dockerignore \
                                "$DEPLOY_USER@$DEPLOY_HOST:$DEPLOY_DIR/"
                            scp deploy/ensure-employee-contract-signing-key.sh \
                                "$DEPLOY_USER@$DEPLOY_HOST:$DEPLOY_DIR/"

                            ssh "$DEPLOY_USER@$DEPLOY_HOST" "
                                set -e
                                test -s '$stage_dir/$server_name'
                                test -s '$stage_dir/$runtime_name'
                                test -s '$stage_dir/$runtime_name.sha256'
                                grep -qx '$runtime_sha  $runtime_name' '$stage_dir/$runtime_name.sha256'
                                (cd '$stage_dir' && sha256sum -c '$runtime_name.sha256')
                                list=/tmp/wechat-ocr-runtime.$BUILD_NUMBER.list
                                tar -tvzf '$stage_dir/$runtime_name' > \"\$list\"
                                for required in \
                                    opt/wechat/wxocr \
                                    opt/wechat/libwxocr.so \
                                    opt/wechat/libmmmojo.so \
                                    opt/wechat/libowl.so \
                                    opt/wechat/ocr_model/text_det_fp16_v2.xnet \
                                    opt/wechat/ocr_model/text_rec_zh13562_fp16_v2.xnet \
                                    opt/wechat-ocr-sdk/bin/wechatocr-worker \
                                    opt/wechat-ocr-sdk/lib/libWeChatOCR.so.0.2.1; do
                                    awk -v path=\"\$required\" '\$1 !~ /^l/ && \$NF == path && \$3 > 0 { found=1 } END { exit !found }' \"\$list\" >/dev/null \
                                        || { echo \"OCR runtime missing or empty: \$required\" >&2; rm -f \"\$list\"; exit 1; }
                                done
                                grep -Fq 'opt/wechat-ocr-sdk/lib/libWeChatOCR.so -> libWeChatOCR.so.0.2.1' \"\$list\"
                                grep -Fq 'opt/wechat-ocr-sdk/lib/libWeChatOCR.so.1 -> libWeChatOCR.so.0.2.1' \"\$list\"
                                rm -f \"\$list\"
                                mkdir -p '$DEPLOY_DIR/pandora_server/target'
                                rm -f '$DEPLOY_DIR/pandora_server/target'/server-*.jar
                                mv '$stage_dir/$server_name' '$DEPLOY_DIR/pandora_server/target/'
                                mv '$stage_dir/$runtime_name' '$DEPLOY_DIR/pandora_server/target/'
                                mv '$stage_dir/$runtime_name.sha256' '$DEPLOY_DIR/pandora_server/target/'
                                rmdir '$stage_dir'
                            "

                            # ── 在部署目标构建镜像并重启容器 ──
                            # 流水线环境无嵌套容器能力，故镜像在部署目标构建。
                            # 镜像就在运行它的机器上构建，因此不存在分发需求，
                            # 本项目不引入镜像仓库。
                            ssh "$DEPLOY_USER@$DEPLOY_HOST" "
                                set -e
                                cd $DEPLOY_DIR
                                test -s $DEPLOY_DIR/ai.env
                                bash $DEPLOY_DIR/ensure-employee-contract-signing-key.sh $DEPLOY_DIR/ai.env
                                docker build -t $IMAGE_NAME:$BUILD_NUMBER .
                                # Maintenance window: no old/new application may write while preflight runs.
                                # Explicit decisions are provisioned by the operator; never auto-select ambiguities.
                                test -s '$DEPLOY_DIR/organization-migration/decisions.json'
                                if docker inspect pandora >/dev/null 2>&1; then
                                    docker stop pandora
                                fi
                                docker run --rm --network $DOCKER_NET \\
                                    -e DB_HOST=$DB_CONTAINER -e DB_USER=root -e DB_NAME=$DB_NAME -e DB_PASSWORD=$DB_PASSWORD \\
                                    --entrypoint java $IMAGE_NAME:$BUILD_NUMBER \\
                                    -Dloader.main=com.pandora.server.OrganizationMigrationCli -cp /app/app.jar \\
                                    org.springframework.boot.loader.launch.PropertiesLauncher baseline
                                docker run --rm --network $DOCKER_NET \\
                                    -e DB_HOST=$DB_CONTAINER -e DB_USER=root -e DB_NAME=$DB_NAME -e DB_PASSWORD=$DB_PASSWORD \\
                                    -v '$DEPLOY_DIR/organization-migration:/migration:ro' python:3.12-alpine \\
                                    sh -c 'pip install --no-cache-dir -r /migration/legacy-affiliation-requirements.txt && python /migration/legacy-affiliation-preflight.py --decisions /migration/decisions.json'
                                # Nonzero preflight stops this set -e script before the new migrations/application.
                                docker run --rm --network $DOCKER_NET \\
                                    -e DB_HOST=$DB_CONTAINER -e DB_USER=root -e DB_NAME=$DB_NAME -e DB_PASSWORD=$DB_PASSWORD \\
                                    --entrypoint java $IMAGE_NAME:$BUILD_NUMBER \\
                                    -Dloader.main=com.pandora.server.OrganizationMigrationCli -cp /app/app.jar \\
                                    org.springframework.boot.loader.launch.PropertiesLauncher migrate
                                docker rm -f pandora 2>/dev/null || true
                                docker run -d --init --name pandora \\
                                    --network $DOCKER_NET \\
                                    --user 100:101 \\
                                    --restart unless-stopped \\
                                    -m $APP_MEMORY \\
                                    -p $APP_PORT:8080 \\
                                    --env-file $DEPLOY_DIR/ai.env \\
                                    -e SPRING_PROFILES_ACTIVE=prod \\
                                    -e DB_HOST=$DB_CONTAINER \\
                                    -e DB_USER=root \\
                                    -e DB_NAME=$DB_NAME \\
                                    -e DB_PASSWORD=$DB_PASSWORD \\
                                    -e SSL_ENABLED=true \\
                                    -e SSL_KEYSTORE=file:/certs/pandora.p12 \\
                                    -e SSL_KEYSTORE_PASSWORD=$DB_PASSWORD \\
                                    -e HTTP_PROXY= -e HTTPS_PROXY= -e ALL_PROXY= \\
                                    -e NO_PROXY=$OSS_NO_PROXY -e no_proxy=$OSS_NO_PROXY \\
                                    -v $DEPLOY_DIR/certs:/certs:ro \\
                                    $IMAGE_NAME:$BUILD_NUMBER
                            "
                        '''
                    }
                }
            }
        }

        stage('验证') {
            steps {
                // 应用启动含数据库迁移，需等待其真正就绪而非只等容器起来
                // 同上：dash 不支持 pipefail，这里只用 set -eu
                sshagent(credentials: ['ecs-deploy-key']) {
                    sh '''
                        set -eu
                        echo "等待应用就绪..."
                        # -k：本环境用自签名证书（原因见 application.yml 的 server.ssl 段）
                        for i in $(seq 1 60); do
                            if curl --noproxy "$DEPLOY_HOST" -fsSk "https://$DEPLOY_HOST:$APP_PORT/actuator/health" > /dev/null 2>&1; then
                                echo "健康检查通过（第 $i 次尝试）"
                                exit 0
                            fi
                            sleep 3
                        done
                        echo "!! 健康检查 180 秒内未通过" >&2
                        ssh -o BatchMode=yes -o ConnectTimeout=10 "$DEPLOY_USER@$DEPLOY_HOST" "docker logs --tail 50 pandora" >&2 || true
                        exit 1
                    '''
                }
            }
        }
    }

    post {
        always {
            junit testResults: 'pandora_server/target/surefire-reports/*.xml', allowEmptyResults: true
            archiveArtifacts artifacts: 'pandora_server/target/site/jacoco/**,pandora_actions/coverage/lcov.info,.ci-artifacts/*coverage.json', allowEmptyArchive: true
        }
        failure {
            echo '流水线失败 —— 后续阶段未执行。部署目标上的容器可能仍是上一版。'
        }
        success {
            echo "部署完成：$IMAGE_NAME 已被重新构建并启动（本次标签见构建号）"
        }
    }
}
