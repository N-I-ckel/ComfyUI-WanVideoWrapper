# ComfyUI with WanVideoWrapper - Multi-stage build
FROM nvidia/cuda:12.1.0-cudnn8-runtime-ubuntu22.04 AS base

# 環境変数の設定
ENV DEBIAN_FRONTEND=noninteractive \
    PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    CUDA_HOME=/usr/local/cuda \
    TORCH_CUDA_ARCH_LIST="7.0 7.5 8.0 8.6 8.9 9.0+PTX" \
    FORCE_CUDA=1

# システムパッケージのインストール
RUN apt-get update && apt-get install -y \
    python3.10 \
    python3-pip \
    python3-dev \
    git \
    wget \
    curl \
    libgl1 \
    libglib2.0-0 \
    libsm6 \
    libxext6 \
    libxrender-dev \
    libgomp1 \
    ffmpeg \
    libavcodec-extra \
    && rm -rf /var/lib/apt/lists/* \
    && ln -s /usr/bin/python3.10 /usr/bin/python

# pipのアップグレード
RUN python -m pip install --upgrade pip setuptools wheel

# 作業ディレクトリの作成
WORKDIR /app

# PyTorchとtorchvisionのインストール（CUDA 12.1対応）
RUN pip install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu121

# ビルドステージ
FROM base AS builder

# ComfyUIのクローン
RUN git clone https://github.com/comfyanonymous/ComfyUI.git /app/ComfyUI

# ComfyUIの依存関係をインストール
WORKDIR /app/ComfyUI
RUN pip install -r requirements.txt

# WanVideoWrapperの依存関係をコピーしてインストール
COPY requirements.txt /tmp/wanvideo-requirements.txt
COPY pyproject.toml /tmp/wanvideo-pyproject.toml

RUN pip install -r /tmp/wanvideo-requirements.txt

# 追加の推奨パッケージ
RUN pip install transformers opencv-python pillow numpy

# 最終ステージ
FROM base AS runtime

# builderステージからComfyUIをコピー
COPY --from=builder /app/ComfyUI /app/ComfyUI
COPY --from=builder /usr/local/lib/python3.10/dist-packages /usr/local/lib/python3.10/dist-packages

# WanVideoWrapperのソースコードをコピー
WORKDIR /app/ComfyUI/custom_nodes/ComfyUI-WanVideoWrapper
COPY . .

# ディレクトリ構造の作成
RUN mkdir -p /app/ComfyUI/models/text_encoders \
    /app/ComfyUI/models/clip_vision \
    /app/ComfyUI/models/diffusion_models \
    /app/ComfyUI/models/vae \
    /app/ComfyUI/models/controlnet \
    /app/ComfyUI/models/loras \
    /app/ComfyUI/input \
    /app/ComfyUI/output \
    /app/ComfyUI/temp \
    /root/.cache/huggingface

# ボリュームの定義
VOLUME ["/app/ComfyUI/models", "/app/ComfyUI/output", "/root/.cache/huggingface"]

# ポートの公開
EXPOSE 8188

# 作業ディレクトリ
WORKDIR /app/ComfyUI

# ヘルスチェック
HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=3 \
    CMD curl -f http://localhost:8188/ || exit 1

# ComfyUIの起動
CMD ["python", "main.py", "--listen", "0.0.0.0", "--port", "8188"]
