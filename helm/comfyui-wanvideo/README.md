# ComfyUI-WanVideo Helm Chart

このHelm ChartはComfyUI with WanVideoWrapperをKubernetesクラスタにデプロイするためのものです。

## 前提条件

- Kubernetes 1.24+
- Helm 3.8+
- NVIDIA GPU Operator（GPU対応クラスタ）
- PersistentVolume provisioner support

## インストール

### リポジトリの追加（公開されている場合）

```bash
helm repo add comfyui-wanvideo https://your-repo-url.com
helm repo update
```

### ローカルからのインストール

```bash
# Helm Chartのディレクトリに移動
cd helm/comfyui-wanvideo

# インストール
helm install comfyui-wanvideo . \
  --namespace comfyui \
  --create-namespace
```

### values.yamlのカスタマイズ

```bash
# values.yamlをコピー
cp values.yaml my-values.yaml

# 必要な設定を編集
vi my-values.yaml

# カスタムvaluesでインストール
helm install comfyui-wanvideo . \
  --namespace comfyui \
  --create-namespace \
  --values my-values.yaml
```

### コマンドラインでの値の上書き

```bash
helm install comfyui-wanvideo . \
  --namespace comfyui \
  --create-namespace \
  --set image.repository=your-registry.com/comfyui-wanvideo \
  --set image.tag=1.2.8 \
  --set persistence.models.size=200Gi \
  --set resources.requests.nvidia\.com/gpu=2
```

## アンインストール

```bash
helm uninstall comfyui-wanvideo --namespace comfyui
```

## アップグレード

```bash
helm upgrade comfyui-wanvideo . \
  --namespace comfyui \
  --values my-values.yaml
```

## 設定パラメータ

| パラメータ | 説明 | デフォルト値 |
|-----------|------|-------------|
| `replicaCount` | レプリカ数 | `1` |
| `image.repository` | Dockerイメージリポジトリ | `comfyui-wanvideo` |
| `image.tag` | イメージタグ | `latest` |
| `image.pullPolicy` | イメージプルポリシー | `IfNotPresent` |
| `service.type` | Serviceタイプ | `LoadBalancer` |
| `service.port` | Serviceポート | `8188` |
| `ingress.enabled` | Ingressを有効化 | `false` |
| `ingress.hosts` | Ingressホスト名 | `comfyui.example.com` |
| `resources.requests.cpu` | CPU要求量 | `4` |
| `resources.requests.memory` | メモリ要求量 | `16Gi` |
| `resources.requests.nvidia.com/gpu` | GPU要求数 | `1` |
| `persistence.models.size` | モデルストレージサイズ | `100Gi` |
| `persistence.output.size` | 出力ストレージサイズ | `50Gi` |
| `persistence.huggingfaceCache.size` | HFキャッシュサイズ | `20Gi` |
| `nodeSelector` | ノードセレクタ | `accelerator: nvidia-gpu` |

## 使用例

### 1. GPU数を2に増やす

```bash
helm install comfyui-wanvideo . \
  --set resources.requests.nvidia\.com/gpu=2 \
  --set resources.limits.nvidia\.com/gpu=2
```

### 2. Ingressを有効化

```yaml
# my-values.yaml
ingress:
  enabled: true
  className: nginx
  hosts:
    - host: comfyui.mydomain.com
      paths:
        - path: /
          pathType: Prefix
```

```bash
helm install comfyui-wanvideo . --values my-values.yaml
```

### 3. カスタムストレージクラスを使用

```yaml
# my-values.yaml
persistence:
  models:
    storageClass: fast-ssd
    size: 200Gi
```

### 4. Hugging Face認証トークンを設定

```yaml
# my-values.yaml
envFromSecret:
  HF_TOKEN: "your_huggingface_token_here"
```

または、コマンドラインで：

```bash
helm install comfyui-wanvideo . \
  --set envFromSecret.HF_TOKEN=your_token
```

## トラブルシューティング

### Podが起動しない

```bash
# Podの状態確認
kubectl get pods -n comfyui

# イベント確認
kubectl describe pod -n comfyui <pod-name>

# ログ確認
kubectl logs -n comfyui <pod-name>
```

### GPUが認識されない

```bash
# GPU Operatorの確認
kubectl get pods -n gpu-operator

# Podで確認
kubectl exec -it -n comfyui <pod-name> -- nvidia-smi
```

### PVCがBound状態にならない

```bash
# PVCの状態確認
kubectl get pvc -n comfyui

# StorageClassの確認
kubectl get storageclass
```

## ライセンス

Apache License 2.0
