// ═══════════════════════════════════════════════════════════════
// Pandora Actions 流水线
//
// 结构：构建客户端 → 自足校验 → 测试并打包服务端 → 契约链路校验 → 部署 → 验证
//
// ⚠️ 阶段顺序不可调换
//    1. 客户端产物必须在服务端打包【之前】拷贝进资源目录。
//       顺序反了 jar 里会缺少管理端页面 —— 而应用仍能正常启动，
//       只在访问 /admins 时才失败。这类失败极难定位。
//       本项目已踩过一次同类问题（产物曾被放到错误的资源根目录）。
//    2. 两道校验都必须在部署【之前】：
//       自足校验要的是刚构建出来的产物，契约校验要的是刚打包出来的 jar。
//       挪到部署之后，能验的就只剩「已经上线的这一版」，验出问题也已发布。
//
// 两道校验（任一失败即阻断；判据与误报边界分别写在各自脚本的文件头）
//    自足校验   openspec/specs/self-contained-build/
//               ├ 产物中不得出现清单外的外部域名（清单在 check-self-contained.sh）
//               ├ 渲染引擎本地化：引导脚本 useLocalCanvasKit 为 true + canvaskit/ 随产物
//               └ 中文字体内嵌：字体文件确实在产物里
//    契约链路   openspec/specs/api-contract/
//               ├ 实现派生出的契约 与 已提交的 openapi.json 一致（漂移被检出）
//               └ 已提交的契约 与 已提交的生成客户端一致（契约更新后未重新生成）
//
// ⚠️ 员工端只校到「构建参数与资源」这一层
//    员工端的交付形态是 APK，而本镜像里没有 Android SDK（ci/Dockerfile 造的镜像
//    没有装，且平台用的是那份 Dockerfile 的粘贴副本 —— 改仓库不生效，装不进去）。
//    故此处构建员工端【Web 形态】并用同一套判据校验：禁用 CDN、内嵌字体、
//    引擎本地化这三条约束都在 Dart 代码与构建参数里，两种形态同源。
//    **APK 打包这一层未在 CI 校验** —— 这条记录在此，不假装检过。
//
// 凭据处理
//    本文件提交进版本库，因此【不含任何凭据】，只有凭据标识符。
//    实际值由平台的凭据管理提供，日志中自动脱敏。
//    环境相关的值集中在 environment 块，改这些不必动流程。
//
// 见 openspec/changes/containerize-and-ci/
// ═══════════════════════════════════════════════════════════════

pipeline {
    agent any

    environment {
        // ── 环境相关的值：集中在此，流程中只引用变量 ──
        DEPLOY_HOST  = '8.153.105.132'
        DEPLOY_USER  = 'root'
        DEPLOY_DIR   = '/opt/pandora'
        APP_PORT     = '8080'
        APP_MEMORY   = '512m'          // 部署目标 1.7GB，与数据库容器共享
        IMAGE_NAME   = 'pandora-server'
        DOCKER_NET   = 'pandora-net'
        DB_CONTAINER = 'pandora-mysql' // 应用经容器名访问数据库，不走宿主机端口
        DB_NAME      = 'pandora'
    }

    options {
        timestamps()
        // 部署不可并发：两个构建同时跑会互相覆盖容器
        disableConcurrentBuilds()
        buildDiscarder(logRotator(numToKeepStr: '20'))
    }

    stages {

        stage('构建客户端') {
            steps {
                echo '构建管理端 Web 产物并拷贝进服务端资源目录'
                // ⚠️ 这里的拷贝必须发生在下一阶段打包之前（见文件头第 1 条）。
                // 脚本内保留两条定点断言（CanvasKit 本地化 + 中文字体存在）；
                // 更完整的外部域名扫描在下一阶段。
                sh './scripts/build-admin-web.sh'
            }
        }

        stage('自足校验') {
            steps {
                echo '校验两端产物自足 —— 外部域名引用、本地渲染引擎、内嵌中文字体'
                // 判据：清单一律失败、清单内逐条写明理由；二进制文件与许可清单
                // 不参与扫描（它们只带许可证与命名空间里的域名，不是运行时引用）。
                // 详表见 scripts/check-self-contained.sh 的文件头。
                sh './scripts/check-self-contained.sh pandora_actions/build/web 管理端'

                // 员工端：CI 里只能构建 Web 形态（无 Android SDK，见文件头说明）。
                // 产物落在 build/web-field/，不会拷进服务端资源目录。
                sh './scripts/build-employee-web.sh'
                sh './scripts/check-self-contained.sh pandora_actions/build/web-field "员工端（Web 形态，非 APK）"'
            }
        }

        stage('测试并打包服务端') {
            steps {
                dir('pandora_server') {
                    sh './mvnw -B test'
                    sh './mvnw -B package -DskipTests'
                }
            }
        }

        stage('契约链路校验') {
            steps {
                echo '校验契约链路：实现派生 → 已提交契约 → 生成客户端'
                // ① 漂移：离线起刚打包好的 jar 取 /v3/api-docs，与已提交的
                //    pandora_server/openapi.json 逐键比对（不连库、不用 8080）。
                sh './scripts/check-contract-drift.sh'
                // ② 滞后：清缓存重跑生成器，产物应与已提交的客户端逐字节相同。
                //    约一分钟（pub get + 全量重建）。
                sh './scripts/check-generated-clients.sh'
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
                            # 保留目录结构，使 Dockerfile 中的 COPY 路径成立
                            ssh -o StrictHostKeyChecking=accept-new \
                                "$DEPLOY_USER@$DEPLOY_HOST" \
                                "mkdir -p $DEPLOY_DIR/pandora_server/target"

                            scp pandora_server/target/server-*.jar \
                                "$DEPLOY_USER@$DEPLOY_HOST:$DEPLOY_DIR/pandora_server/target/"
                            scp Dockerfile .dockerignore \
                                "$DEPLOY_USER@$DEPLOY_HOST:$DEPLOY_DIR/"

                            # ── 在部署目标构建镜像并重启容器 ──
                            # 流水线环境无嵌套容器能力，故镜像在部署目标构建。
                            # 镜像就在运行它的机器上构建，因此不存在分发需求，
                            # 本项目不引入镜像仓库。
                            ssh "$DEPLOY_USER@$DEPLOY_HOST" "
                                set -e
                                cd $DEPLOY_DIR
                                docker build -t $IMAGE_NAME:$BUILD_NUMBER .
                                docker rm -f pandora 2>/dev/null || true
                                # AI 的密钥来自部署目标上的 ai.env，不进版本库、
                                # 不进流水线日志。缺席时建一个空的 —— --env-file
                                # 指向不存在的文件会让 docker run 直接失败，而
                                # 「没有 AI 配置」应当是可接受的运行状态：应用照
                                # 规格抛错拒绝分析，而不是起不来。
                                # 见 openspec/specs/ai-insight 的「不降级」一条。
                                [ -f ai.env ] || : > ai.env
                                docker run -d --name pandora \\
                                    --env-file $DEPLOY_DIR/ai.env \\
                                    --network $DOCKER_NET \\
                                    --restart unless-stopped \\
                                    -m $APP_MEMORY \\
                                    -p $APP_PORT:8080 \\
                                    -e DB_HOST=$DB_CONTAINER \\
                                    -e DB_USER=root \\
                                    -e DB_NAME=$DB_NAME \\
                                    -e DB_PASSWORD=$DB_PASSWORD \\
                                    -e SSL_ENABLED=true \\
                                    -e SSL_KEYSTORE=file:/certs/pandora.p12 \\
                                    -e SSL_KEYSTORE_PASSWORD=$DB_PASSWORD \\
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
                sh '''
                    set -eu
                    echo "等待应用就绪..."
                    # -k：本环境用自签名证书（原因见 application.yml 的 server.ssl 段）
                    for i in $(seq 1 30); do
                        if curl -fsSk "https://$DEPLOY_HOST:$APP_PORT/actuator/health" > /dev/null 2>&1; then
                            echo "健康检查通过（第 $i 次尝试）"
                            exit 0
                        fi
                        sleep 3
                    done
                    echo "!! 健康检查 90 秒内未通过" >&2
                    ssh "$DEPLOY_USER@$DEPLOY_HOST" "docker logs --tail 50 pandora" >&2 || true
                    exit 1
                '''
            }
        }
    }

    post {
        failure {
            echo '流水线失败 —— 后续阶段未执行。部署目标上的容器可能仍是上一版。'
        }
        success {
            echo "部署完成：$IMAGE_NAME 已被重新构建并启动（本次标签见构建号）"
        }
    }
}
