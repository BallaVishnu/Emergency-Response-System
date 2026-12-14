// ======================================================================
//  Jenkinsfile  -  Emergency Response System
//  Stage set at PR-03: checkout -> unit tests -> build images -> push to Docker Hub
// ======================================================================

// Every deployable service is one line here. When you split the monolith
// into microservices later, you only add lines to this list.
def SERVICES = [
  [name: 'api',      context: 'backend',  image: 'emergency-api'],
  [name: 'frontend', context: 'frontend', image: 'emergency-frontend'],
]

pipeline {
  agent any

  options {
    timestamps()
    disableConcurrentBuilds()
    timeout(time: 20, unit: 'MINUTES')
    buildDiscarder(logRotator(numToKeepStr: '5'))
  }

  // "GitHub hook trigger for GITScm polling"  (same switch as the checkbox in the job UI)
  triggers { githubPush() }

  environment {
    // Jenkins credential "dockerhub-creds" (Username + access token).
    // Creates DOCKERHUB_USR and DOCKERHUB_PSW automatically (PSW is masked in logs).
    DOCKERHUB = credentials('dockerhub-creds')
  }

  stages {

    stage('Init') {
      steps {
        script {
          env.IMAGE_TAG = "${env.BUILD_NUMBER}-${env.GIT_COMMIT.take(7)}"
          currentBuild.displayName = "#${env.BUILD_NUMBER} (${env.IMAGE_TAG})"
        }
        sh '''
          echo "Image tag for this build: $IMAGE_TAG"
          java -version 2>&1 | head -1
          mvn -v | head -1
          docker --version
        '''
      }
    }

    stage('Unit tests (backend)') {
      steps {
        dir('backend') {
          sh 'mvn -B -ntp clean test'
        }
      }
      post {
        always {
          junit allowEmptyResults: true, testResults: 'backend/target/surefire-reports/*.xml'
        }
      }
    }

    stage('Build Docker images') {
      steps {
        script {
          for (svc in SERVICES) {
            def repo = "${env.DOCKERHUB_USR}/${svc.image}"
            sh "docker build -t ${repo}:${env.IMAGE_TAG} -t ${repo}:latest ${svc.context}"
          }
        }
      }
    }

    stage('Push to Docker Hub') {
      steps {
        sh 'echo "$DOCKERHUB_PSW" | docker login -u "$DOCKERHUB_USR" --password-stdin'
        script {
          for (svc in SERVICES) {
            def repo = "${env.DOCKERHUB_USR}/${svc.image}"
            sh "docker push ${repo}:${env.IMAGE_TAG}"
            sh "docker push ${repo}:latest"
          }
        }
      }
    }
  }

  post {
    always {
      sh 'docker logout || true'
      sh 'docker image prune -f || true'
    }
    success { echo "Build OK - images pushed with tag ${env.IMAGE_TAG}" }
    failure { echo 'Build FAILED - open "Console Output" and read the first red error.' }
  }
}
