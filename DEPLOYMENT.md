# ComfyUI-WanVideoWrapper デプロイメントガイド

このドキュメントでは、ComfyUI-WanVideoWrapperをDocker ComposeおよびKubernetesで展開する方法を説明します。

## 目次

- [前提条件](#前提条件)
- [Docker Composeでのデプロイ](#docker-composeでのデプロイ)
- [Kubernetesでのデプロイ](#kubernetesでのデプロイ)
- [環境変数の設定](#環境変数の設定)
- [モデルのダウンロード](#モデルのダウンロード)
- [トラブルシューティング](#トラブルシューティング)

---

## 前提条件

### 共通要件

- **GPU**: NVIDIA GPU（CUDA対応）
- **VRAM**: 最小8GB（推奨16GB以上）
- **システムメモリ**: 最小16GB（推奨32GB以上）
- **ストレージ**: 最小100GB（モデルおよび出力用）
- **OS**: Linux（Ubuntu 20.04/22.04推奨）

### Docker Composeの場合

- Docker Engine 20.10以降
- Docker Compose V2
- NVIDIA Container Toolkit（nvidia-docker2）

#### NVIDIA Container Toolkitのインストール

```bash
# リポジトリの追加
distribution=$(. /etc/os-release;echo $ID$VERSION_ID)
curl -fsSL https://nvidia.github.io/libnvidia-container/gpgkey | sudo gpg --dearmor -o /usr/share/keyrings/nvidia-container-toolkit-keyring.gpg
curl -s -L https://nvidia.github.io/libnvidia-container/$distribution/libnvidia-container.list | \
    sed 's#deb https://#deb [signed-by=/usr/share/keyrings/nvidia-container-toolkit-keyring.gpg] https://#g' | \
    sudo tee /etc/apt/sources.list.d/nvidia-container-toolkit.list

# インストール
sudo apt-get update
sudo apt-get install -y nvidia-container-toolkit

# Dockerの再起動
sudo systemctl restart docker

# 動作確認
docker run --rm --gpus all nvidia/cuda:12.1.0-base-ubuntu22.04 nvidia-smi
```

### Kubernetesの場合

- Kubernetes 1.24以降
- kubectl
- NVIDIA GPU Operator（GPU対応クラスタ）
- Persistent Volumeのプロビジョニング機能
- Ingress Controller（オプション）

#### NVIDIA GPU Operatorのインストール

```bash
# Helmのインストール（未インストールの場合）
curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash

# NVIDIA GPU Operatorのインストール
helm repo add nvidia https://helm.ngc.nvidia.com/nvidia
helm repo update
helm install --wait --generate-name \
    -n gpu-operator --create-namespace \
    nvidia/gpu-operator
```

---

## Docker Composeでのデプロイ

### 1. リポジトリのクローン

```bash
git clone https://github.com/kijai/ComfyUI-WanVideoWrapper.git
cd ComfyUI-WanVideoWrapper
```

### 2. 環境変数の設定（オプション）

`.env`ファイルを作成して、必要な環境変数を設定します：

```bash
# .env
HF_TOKEN=your_huggingface_token_here  # プライベートモデル用（オプション）
# HTTP_PROXY=http://proxy.example.com:8080
# HTTPS_PROXY=http://proxy.example.com:8080
```

### 3. イメージのビルド

```bash
docker compose build
```

ビルドには約10〜20分かかります（ネットワーク速度による）。

### 4. コンテナの起動

```bash
docker compose up -d
```

### 5. ログの確認

```bash
docker compose logs -f comfyui-wanvideo
```

### 6. ComfyUIへのアクセス

ブラウザで以下のURLにアクセスします：

```
http://localhost:8188
```

### 7. コンテナの停止

```bash
docker compose down
```

### 8. ボリュームのクリーンアップ（注意: データが削除されます）

```bash
docker compose down -v
```

---

## Kubernetesでのデプロイ

### 1. イメージのビルドとプッシュ

まず、Dockerイメージをビルドして、コンテナレジストリにプッシュします：

```bash
# イメージのビルド
docker build -t your-registry.com/comfyui-wanvideo:1.2.8 .

# イメージのプッシュ
docker push your-registry.com/comfyui-wanvideo:1.2.8
```

### 2. マニフェストファイルの編集

#### a. `k8s/deployment.yaml`のイメージURLを更新

```yaml
spec:
  template:
    spec:
      containers:
        - name: comfyui-wanvideo
          image: your-registry.com/comfyui-wanvideo:1.2.8  # 更新
```

#### b. `k8s/deployment.yaml`のNodeSelectorを環境に合わせて更新

```yaml
nodeSelector:
  accelerator: nvidia-gpu  # クラスタのラベルに合わせて変更
  # または
  # node.kubernetes.io/instance-type: g4dn.xlarge  # AWSの例
```

#### c. `k8s/ingress.yaml`のホスト名を更新

```yaml
spec:
  rules:
    - host: comfyui.your-domain.com  # 適切なドメイン名に変更
```

#### d. `k8s/pvc.yaml`のStorageClassを設定（環境による）

```yaml
spec:
  storageClassName: fast-ssd  # クラスタのStorageClassに合わせて変更
```

### 3. Secretの設定（オプション）

Hugging Face認証トークンを設定する場合：

```bash
kubectl create secret generic comfyui-wanvideo-secret \
  -n comfyui \
  --from-literal=HF_TOKEN=your_huggingface_token_here
```

または、`k8s/secret.yaml`を編集して適用します。

### 4. デプロイの実行

#### Kustomizeを使用する場合（推奨）

```bash
# ドライランで確認
kubectl apply -k k8s/ --dry-run=client

# 適用
kubectl apply -k k8s/
```

#### 個別にマニフェストを適用する場合

```bash
# Namespaceの作成
kubectl apply -f k8s/namespace.yaml

# ConfigMapとSecretの作成
kubectl apply -f k8s/configmap.yaml
kubectl apply -f k8s/secret.yaml

# PersistentVolumeClaimの作成
kubectl apply -f k8s/pvc.yaml

# Deploymentの作成
kubectl apply -f k8s/deployment.yaml

# Serviceの作成
kubectl apply -f k8s/service.yaml

# Ingressの作成（オプション）
kubectl apply -f k8s/ingress.yaml
```

### 5. デプロイ状況の確認

```bash
# Podの状態確認
kubectl get pods -n comfyui

# ログの確認
kubectl logs -f -n comfyui deployment/comfyui-wanvideo

# サービスの確認
kubectl get svc -n comfyui

# Ingressの確認
kubectl get ingress -n comfyui
```

### 6. ComfyUIへのアクセス

#### LoadBalancerを使用する場合

```bash
# External IPの確認
kubectl get svc -n comfyui comfyui-wanvideo-service

# ブラウザでアクセス
# http://<EXTERNAL-IP>:8188
```

#### NodePortを使用する場合

```bash
# NodePortの確認
kubectl get svc -n comfyui comfyui-wanvideo-service

# ブラウザでアクセス
# http://<NODE-IP>:<NODE-PORT>
```

#### Ingressを使用する場合

```bash
# ブラウザでアクセス
# http://comfyui.your-domain.com
```

### 7. ポートフォワード（開発/テスト用）

```bash
kubectl port-forward -n comfyui svc/comfyui-wanvideo-service 8188:8188

# ブラウザでアクセス
# http://localhost:8188
```

### 8. デプロイの削除

```bash
# Kustomizeを使用した場合
kubectl delete -k k8s/

# または個別に削除
kubectl delete -f k8s/
```

---

## 環境変数の設定

### 主要な環境変数

| 変数名 | 説明 | デフォルト値 | 必須 |
|--------|------|-------------|------|
| `NVIDIA_VISIBLE_DEVICES` | 使用するGPU | `all` | はい |
| `NVIDIA_DRIVER_CAPABILITIES` | GPUドライバの機能 | `compute,utility` | はい |
| `HF_HOME` | Hugging Faceキャッシュディレクトリ | `/root/.cache/huggingface` | いいえ |
| `HF_TOKEN` | Hugging Face認証トークン | - | いいえ |
| `TRANSFORMERS_CACHE` | Transformersキャッシュディレクトリ | `${HF_HOME}/transformers` | いいえ |
| `HTTP_PROXY` | HTTPプロキシ | - | いいえ |
| `HTTPS_PROXY` | HTTPSプロキシ | - | いいえ |

### Docker Composeでの設定方法

`docker-compose.yml`の`environment`セクションを編集：

```yaml
environment:
  - HF_TOKEN=${HF_TOKEN}
  - HTTP_PROXY=${HTTP_PROXY}
```

### Kubernetesでの設定方法

#### ConfigMapの使用

`k8s/configmap.yaml`を編集：

```yaml
data:
  MY_CONFIG: "value"
```

#### Secretの使用

```bash
kubectl create secret generic comfyui-wanvideo-secret \
  -n comfyui \
  --from-literal=HF_TOKEN=your_token
```

---

## モデルのダウンロード

### 推奨モデル

WanVideoWrapperを使用するには、以下のモデルをダウンロードする必要があります：

#### 1. Transformerモデル

- **場所**: `ComfyUI/models/diffusion_models/`
- **ソース**: https://huggingface.co/Kijai/WanVideo_comfy/

```bash
# Docker Composeの場合
docker compose exec comfyui-wanvideo bash
cd /app/ComfyUI/models/diffusion_models/
# wget または huggingface-cliでダウンロード
```

#### 2. Text Encoder（T5）

- **場所**: `ComfyUI/models/text_encoders/`
- **ソース**: Hugging Faceから自動ダウンロード

#### 3. VAEモデル

- **場所**: `ComfyUI/models/vae/`
- **ソース**: https://huggingface.co/Kijai/WanVideo_comfy/

#### 4. ControlNetモデル（オプション）

- **場所**: `ComfyUI/models/controlnet/`

### モデルの手動配置

#### Docker Composeの場合

```bash
# ホストからコンテナにコピー
docker cp /path/to/model.safetensors comfyui-wanvideo:/app/ComfyUI/models/diffusion_models/

# またはボリュームマウントを使用
# docker-compose.ymlにバインドマウントを追加
volumes:
  - ./models:/app/ComfyUI/models
```

#### Kubernetesの場合

```bash
# Podにコピー
kubectl cp /path/to/model.safetensors \
  comfyui/comfyui-wanvideo-xxx:/app/ComfyUI/models/diffusion_models/

# またはPersistentVolumeに直接配置
# クラウドストレージのマウント機能を使用
```

### Hugging Face CLIを使用したダウンロード

```bash
# コンテナ内で実行
pip install huggingface-hub[cli]

# ログイン（トークンが必要な場合）
huggingface-cli login

# モデルのダウンロード
huggingface-cli download Kijai/WanVideo_comfy \
  --local-dir /app/ComfyUI/models/diffusion_models/ \
  --include "*.safetensors"
```

---

## トラブルシューティング

### 1. GPUが認識されない

**症状**: `CUDA not available`エラー

**解決方法**:

```bash
# Docker Composeの場合
# nvidia-smiが動作するか確認
docker compose exec comfyui-wanvideo nvidia-smi

# Kubernetesの場合
# GPU Operatorが正しくインストールされているか確認
kubectl get pods -n gpu-operator
```

### 2. メモリ不足エラー

**症状**: `CUDA out of memory`エラー

**解決方法**:

- より小さいモデル（1.3B）を使用
- FP8量子化モデルを使用
- バッチサイズを削減
- ブロックスワップを有効化

### 3. モデルがダウンロードできない

**症状**: `Connection timeout`または`403 Forbidden`

**解決方法**:

```bash
# プロキシ設定を確認
echo $HTTP_PROXY
echo $HTTPS_PROXY

# Hugging Face認証トークンを設定
export HF_TOKEN=your_token

# ネットワーク接続を確認
curl -I https://huggingface.co
```

### 4. Podが起動しない（Kubernetes）

**症状**: Podが`Pending`または`CrashLoopBackOff`状態

**解決方法**:

```bash
# イベントを確認
kubectl describe pod -n comfyui <pod-name>

# ログを確認
kubectl logs -n comfyui <pod-name>

# リソース不足の場合
kubectl top nodes
kubectl get pvc -n comfyui
```

### 5. PersistentVolumeClaimがBound状態にならない

**症状**: PVCが`Pending`状態

**解決方法**:

```bash
# PVCの状態確認
kubectl describe pvc -n comfyui <pvc-name>

# StorageClassの確認
kubectl get storageclass

# Dynamic Provisioningが有効か確認
# または手動でPersistentVolumeを作成
```

### 6. Ingressが機能しない

**症状**: ドメイン名でアクセスできない

**解決方法**:

```bash
# Ingress Controllerがインストールされているか確認
kubectl get pods -n ingress-nginx

# Ingressの状態確認
kubectl describe ingress -n comfyui comfyui-wanvideo-ingress

# DNSの設定確認
nslookup comfyui.your-domain.com
```

---

## パフォーマンス最適化

### Docker Composeの場合

1. **SHM設定の調整**:
   ```yaml
   shm_size: '16gb'  # メモリ使用量に応じて調整
   ```

2. **CPUコア数の調整**:
   ```yaml
   deploy:
     resources:
       limits:
         cpus: '8'
   ```

### Kubernetesの場合

1. **リソースリクエストの調整**:
   ```yaml
   resources:
     requests:
       memory: "32Gi"
       nvidia.com/gpu: "2"  # マルチGPU
   ```

2. **NodeAffinityの設定**:
   ```yaml
   affinity:
     nodeAffinity:
       requiredDuringSchedulingIgnoredDuringExecution:
         nodeSelectorTerms:
           - matchExpressions:
               - key: node.kubernetes.io/instance-type
                 operator: In
                 values:
                   - p3.2xlarge  # AWS GPU instance
   ```

---

## セキュリティのベストプラクティス

1. **Secretの暗号化**:
   - Kubernetes Secretsは暗号化して保存
   - Sealed SecretsやExternal Secrets Operatorの使用を検討

2. **ネットワークポリシー**:
   - 必要な通信のみを許可
   - Ingress/Egress rulesを設定

3. **RBAC**:
   - 最小権限の原則に従う
   - ServiceAccountを適切に設定

4. **イメージのスキャン**:
   - 定期的な脆弱性スキャン
   - 信頼できるベースイメージの使用

---

## 参考リンク

- [ComfyUI公式ドキュメント](https://github.com/comfyanonymous/ComfyUI)
- [WanVideo公式リポジトリ](https://github.com/kijai/ComfyUI-WanVideoWrapper)
- [NVIDIA Container Toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/)
- [Kubernetes GPU Operator](https://docs.nvidia.com/datacenter/cloud-native/gpu-operator/)
- [Docker Compose GPU support](https://docs.docker.com/compose/gpu-support/)

---

## ライセンス

このデプロイメント設定はApache License 2.0の下で提供されます。
ComfyUI-WanVideoWrapper本体のライセンスについては、[LICENSE](LICENSE)ファイルを参照してください。
