# Ortak ayarlar. PROJECT_ID'yi kendi Google Cloud proje kimliğinle değiştir.
export PROJECT_ID="${PROJECT_ID:-PROJE_KIMLIGINI_YAZ}"
export REGION="${REGION:-europe-west1}"
export ZONE="${ZONE:-europe-west1-b}"
export CLUSTER="${CLUSTER:-autoscale-cluster}"
export REPO="${REPO:-autoscale-repo}"
export IMAGE_TAG="${IMAGE_TAG:-1.0.0}"
export IMAGE="${REGION}-docker.pkg.dev/${PROJECT_ID}/${REPO}/autoscale-demo:${IMAGE_TAG}"
# standard  : zonal GKE Standard + açıkça yapılandırılmış Cluster Autoscaler (varsayılan)
# autopilot : GKE Autopilot (düğümleri Google yönetir, düğüm ölçekleme otomatik)
export MODE="${MODE:-standard}"
export MACHINE_TYPE="${MACHINE_TYPE:-e2-standard-2}"
export MIN_NODES="${MIN_NODES:-1}"
export MAX_NODES="${MAX_NODES:-4}"
