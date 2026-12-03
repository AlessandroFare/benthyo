# MobileCLIP embedding model (optional)

Place a 512-dimensional image embedding TFLite model here:

```
mobileclip_512.tflite
```

Recommended: [MobileCLIP-S0](https://github.com/apple/ml-mobileclip) exported to TFLite
with input shape `[1, 224, 224, 3]` (float32, RGB normalized) and output `[1, 512]`.

After adding the model, declare it in `pubspec.yaml` under `flutter.assets`.

## What happens without it

The app does **not** fall back to a colour embedding for anything that reaches
the vector index. With the asset missing:

- photo fingerprints (SHA-256) still work, so duplicate photos are still caught;
- `registerPhoto` skips the embedding upload, so the pgvector index never
  receives vectors from a different space;
- "similar species" returns nothing, and the caller hides the carousel.

This is deliberate: a 16×16 colour grid in the same HNSW index as real CLIP
vectors makes every similarity result meaningless. Real similarity search is
off until a verified model file is dropped here.