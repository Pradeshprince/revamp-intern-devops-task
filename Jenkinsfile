// CI/CD pipeline: Checkout -> Validate -> Build -> Tag -> Test -> Push to ECR -> Deploy to EC2 -> Verify
//
// Agent requirements: Docker with the Compose plugin, AWS CLI v2, curl, ssh/scp.
// Jenkins plugins: Pipeline, Git (SCM polling), SSH Agent.
// AWS access on the agent: an IAM instance role (preferred) or AWS CLI credentials
// allowed to push to the three ECR repositories.

pipeline {
    agent any

    triggers {
        pollSCM('H/5 * * * *')
    }

    options {
        timestamps()
        disableConcurrentBuilds()
        skipDefaultCheckout(true)
        timeout(time: 30, unit: 'MINUTES')
        buildDiscarder(logRotator(numToKeepStr: '20'))
    }

    environment {
        AWS_PROFILE = 'revamp-devops'
        AWS_PAGER = ''
        PATH = "/opt/homebrew/bin:/usr/local/bin:${env.PATH}"

        // Deployment settings: edit these values for your AWS account and EC2 host
        AWS_REGION         = 'ap-south-1'          // AWS region of the ECR repositories
        EC2_USER           = 'ubuntu'              // SSH user on the EC2 host
        SSH_CREDENTIALS_ID = 'ec2-ssh-key-v2'         // Jenkins credential ID (SSH private key) for the EC2 host
        APP_PORT           = '8080'                // Host port Nginx is published on
        DEPLOY_BRANCH      = 'main'                // Only this branch is pushed and deployed

        SERVICES     = 'user-service product-service order-service'
        REMOTE_DIR   = "/home/${EC2_USER}/app"
        COMPOSE_TEST = "ci-${env.BUILD_NUMBER}"
    }

    stages {
        stage('Checkout') {
            steps {
                script {
                    def checkoutInfo = checkout scm
                    env.GIT_SHORT = sh(script: 'git rev-parse --short=7 HEAD', returnStdout: true).trim()
                    env.IMAGE_TAG = "${env.BUILD_NUMBER}-${env.GIT_SHORT}"
                    // Without an account ID (e.g. pull-request builds) images keep local names only
                    env.IS_DEPLOY_BRANCH = (checkoutInfo.GIT_BRANCH in ['origin/main', 'main']).toString()

                    if (env.IS_DEPLOY_BRANCH == 'true') {
                        env.AWS_ACCOUNT_ID = sh(
                            script: 'aws sts get-caller-identity --query Account --output text',
                            returnStdout: true
                        ).trim()

                        if (!(env.AWS_ACCOUNT_ID ==~ /[0-9]{12}/)) {
                            error 'Invalid AWS account ID'
                        }

                        if (!((env.EC2_HOST ?: '') ==~ /([0-9]{1,3}\.){3}[0-9]{1,3}/)) {
                            error 'Configure EC2_HOST in Jenkins global environment'
                        }

                        env.REGISTRY_HOST = "${env.AWS_ACCOUNT_ID.trim()}.dkr.ecr.${env.AWS_REGION}.amazonaws.com"
                        env.REGISTRY = "${env.REGISTRY_HOST}/"
                    } else {
                        env.REGISTRY_HOST = ''
                        env.REGISTRY = ''
                    }

                    currentBuild.displayName = "#${env.BUILD_NUMBER} ${env.IMAGE_TAG}"
                }
                echo "Image tag: ${env.IMAGE_TAG}  Deploy branch: ${env.IS_DEPLOY_BRANCH}"
            }
        }

        stage('Validate') {
            steps {
                script {
                    if (env.IS_DEPLOY_BRANCH == 'true') {
                        if (!env.AWS_ACCOUNT_ID?.trim()) { error 'AWS_ACCOUNT_ID variable is empty' }
                        if (!env.EC2_HOST?.trim())       { error 'EC2_HOST variable is empty' }
                    }
                }
                sh '''
                    set -eu
                    docker compose config --quiet
                    for svc in $SERVICES; do
                        test -f "services/$svc/Dockerfile"
                        test -f "services/$svc/package-lock.json"
                        # Syntax-check the service code without needing Node on the agent
                        docker run --rm -v "$PWD/services/$svc:/app:ro" -w /app node:24-alpine node --check src/index.js
                    done
                '''
            }
        }

        stage('Build') {
            steps {
                sh '''
                    set -eu
                    for svc in $SERVICES; do
                        docker build --platform linux/arm64 --pull -t "$svc:$IMAGE_TAG" "services/$svc"
                    done
                '''
            }
        }

        stage('Tag') {
            steps {
                sh '''
                    set -eu

                    for svc in $SERVICES; do
                        docker image inspect "$svc:$IMAGE_TAG" >/dev/null

                        if [ "$IS_DEPLOY_BRANCH" = "true" ]; then
                            docker tag "$svc:$IMAGE_TAG" "${REGISTRY}$svc:$IMAGE_TAG"
                        fi
                    done
                '''
            }
        }

        stage('Test') {
            environment {
                NGINX_PORT = '127.0.0.1:0'
            }
            steps {
                sh '''
                    set -eu

                    docker compose -p "$COMPOSE_TEST" up -d --no-build --wait --wait-timeout 90

                    BINDING=$(docker compose -p "$COMPOSE_TEST" port nginx 80 | head -n 1)
                    TEST_PORT=${BINDING##*:}

                    for path in users products orders; do
                        echo "Testing /api/$path"
                        curl -fsS --retry 5 --retry-delay 2 --max-time 10 "http://127.0.0.1:$TEST_PORT/api/$path"
                        echo
                    done

                    STATUS=$(curl -sS --max-time 10 -o /dev/null -w '%{http_code}' "http://127.0.0.1:$TEST_PORT/unknown")

                    if [ "$STATUS" != "404" ]; then
                        echo "Expected HTTP 404, received $STATUS"
                        exit 1
                    fi

                    echo "All API tests passed"
                '''
            }
            post {
                always {
                    sh 'docker compose -p "$COMPOSE_TEST" down -v --remove-orphans || true'
                }
            }
        }

        stage('Push to ECR') {
            when { expression { env.IS_DEPLOY_BRANCH == 'true' } }
            steps {
                sh '''#!/usr/bin/env bash
                    set -euo pipefail

                    trap 'docker logout "$REGISTRY_HOST" || echo "WARNING: ECR logout failed"' EXIT

                    aws ecr get-login-password --region "$AWS_REGION" \
                        | docker login --username AWS --password-stdin "$REGISTRY_HOST"
                    for svc in $SERVICES; do
                        docker push "${REGISTRY}$svc:$IMAGE_TAG"
                    done
                '''
            }
        }

        stage('Deploy to EC2') {
            when { expression { env.IS_DEPLOY_BRANCH == 'true' } }
            steps {
                sshagent(credentials: [env.SSH_CREDENTIALS_ID]) {
                    sh '''
                        set -eu

                        SSH_OPTS="-o StrictHostKeyChecking=yes -o BatchMode=yes -o ConnectTimeout=15"
                        TARGET="$EC2_USER@$EC2_HOST"
                        RELEASE="$REMOTE_DIR/releases/$IMAGE_TAG"

                        ssh $SSH_OPTS "$TARGET" "mkdir -p '$REMOTE_DIR/releases' && mkdir '$RELEASE' && mkdir '$RELEASE/nginx'"

                        scp $SSH_OPTS docker-compose.yml "$TARGET:$RELEASE/docker-compose.yml"

                        scp $SSH_OPTS nginx/default.conf "$TARGET:$RELEASE/nginx/default.conf"

                        scp $SSH_OPTS scripts/deploy-release.sh "$TARGET:$RELEASE/deploy-release.sh"

                        ssh $SSH_OPTS "$TARGET" "bash '$RELEASE/deploy-release.sh' '$REMOTE_DIR' '$IMAGE_TAG' '$REGISTRY_HOST' '$AWS_REGION' '$APP_PORT'"
                    '''
                }
            }
        }

        stage('Verify') {
            when { expression { env.IS_DEPLOY_BRANCH == 'true' } }
            steps {
                sh '''
                    set -eu
                    for path in users products orders; do
                        echo "GET http://$EC2_HOST:$APP_PORT/api/$path"
                        curl -fsS --retry 5 --retry-delay 3 --retry-all-errors --max-time 10 \
                            "http://$EC2_HOST:$APP_PORT/api/$path"
                        echo
                    done
                '''
            }
        }
    }

    post {
        success {
            echo "Pipeline succeeded for ${env.IMAGE_TAG}"
        }
        failure {
            echo "Pipeline failed for ${env.IMAGE_TAG}; check the stage logs above"
        }
        always {
            sh '''
                for svc in $SERVICES; do
                    docker image rm -f "$svc:${IMAGE_TAG:-none}" "${REGISTRY:-}$svc:${IMAGE_TAG:-none}" >/dev/null 2>&1 || true
                done
            '''
        }
    }
}
