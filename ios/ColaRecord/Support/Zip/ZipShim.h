#ifndef COLA_ZIP_SHIM_H
#define COLA_ZIP_SHIM_H

#include <stddef.h>
#include <stdint.h>

/// 解压 raw deflate（zip 条目的压缩格式）。成功返回 malloc 分配的缓冲区，
/// 调用方用 cola_free 释放；失败返回 NULL。
uint8_t *cola_inflate_raw(const uint8_t *src, size_t srcLen, size_t *outLen);

/// 压缩为 raw deflate。返回值由调用方用 cola_free 释放。
uint8_t *cola_deflate_raw(const uint8_t *src, size_t srcLen, size_t *outLen);

uint32_t cola_crc32(const uint8_t *data, size_t len);

void cola_free(void *ptr);

#endif /* COLA_ZIP_SHIM_H */
