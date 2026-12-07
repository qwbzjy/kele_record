#include "ZipShim.h"

#include <limits.h>
#include <stdlib.h>
#include <string.h>
#include <zlib.h>

uint8_t *cola_inflate_raw(const uint8_t *src, size_t srcLen, size_t *outLen) {
    if (outLen) *outLen = 0;
    if (srcLen == 0) {
        uint8_t *empty = (uint8_t *)malloc(1);
        return empty;
    }
    if (!src) return NULL;

    z_stream strm;
    memset(&strm, 0, sizeof(strm));
    if (inflateInit2(&strm, -MAX_WBITS) != Z_OK) return NULL;

    size_t cap = srcLen * 4 + 4096;
    if (cap < 8192) cap = 8192;
    uint8_t *out = (uint8_t *)malloc(cap);
    if (!out) {
        inflateEnd(&strm);
        return NULL;
    }

    strm.next_in = (Bytef *)src;
    strm.avail_in = (uInt)srcLen;

    for (;;) {
        if (strm.avail_out == 0 || strm.next_out == NULL) {
            size_t used = strm.next_out ? (size_t)(strm.next_out - out) : 0;
            if (cap > SIZE_MAX / 2) {
                free(out);
                inflateEnd(&strm);
                return NULL;
            }
            size_t newCap = cap * 2;
            uint8_t *grown = (uint8_t *)realloc(out, newCap);
            if (!grown) {
                free(out);
                inflateEnd(&strm);
                return NULL;
            }
            out = grown;
            cap = newCap;
            strm.next_out = out + used;
            strm.avail_out = (uInt)(cap - used);
        }

        int ret = inflate(&strm, Z_NO_FLUSH);
        if (ret == Z_STREAM_END) break;
        if (ret != Z_OK) {
            free(out);
            inflateEnd(&strm);
            return NULL;
        }
        if (strm.avail_in == 0 && strm.avail_out > 0) {
            free(out);
            inflateEnd(&strm);
            return NULL;
        }
    }

    size_t total = (size_t)(strm.next_out - out);
    inflateEnd(&strm);
    if (outLen) *outLen = total;
    return out;
}

uint8_t *cola_deflate_raw(const uint8_t *src, size_t srcLen, size_t *outLen) {
    if (outLen) *outLen = 0;
    if (srcLen == 0) {
        uint8_t *empty = (uint8_t *)malloc(1);
        return empty;
    }
    if (!src) return NULL;

    z_stream strm;
    memset(&strm, 0, sizeof(strm));
    if (deflateInit2(&strm, Z_DEFAULT_COMPRESSION, Z_DEFLATED, -MAX_WBITS, 8,
                     Z_DEFAULT_STRATEGY) != Z_OK) {
        return NULL;
    }

    uLong bound = deflateBound(&strm, (uLong)srcLen);
    size_t cap = (size_t)bound + 128;
    uint8_t *out = (uint8_t *)malloc(cap);
    if (!out) {
        deflateEnd(&strm);
        return NULL;
    }

    strm.next_in = (Bytef *)src;
    strm.avail_in = (uInt)srcLen;
    strm.next_out = out;
    strm.avail_out = (uInt)cap;

    int ret = deflate(&strm, Z_FINISH);
    if (ret != Z_STREAM_END) {
        free(out);
        deflateEnd(&strm);
        return NULL;
    }

    size_t total = (size_t)strm.total_out;
    deflateEnd(&strm);
    if (outLen) *outLen = total;
    return out;
}

uint32_t cola_crc32(const uint8_t *data, size_t len) {
    uLong crc = crc32(0L, Z_NULL, 0);
    while (len > 0) {
        uInt chunk = len > (size_t)UINT_MAX ? (uInt)UINT_MAX : (uInt)len;
        crc = crc32(crc, data, chunk);
        data += chunk;
        len -= chunk;
    }
    return (uint32_t)crc;
}

void cola_free(void *ptr) {
    free(ptr);
}
