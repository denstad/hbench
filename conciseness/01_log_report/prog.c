#include <ctype.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct {
    char *name;
    int64_t count;
    int64_t errors;
    int64_t bytes;
    int64_t sum_lat;
    int64_t *lats;
    size_t lat_cap;
    int64_t min_ms;
    int64_t avg_ms;
    int64_t p95_ms;
    int64_t max_ms;
} Service;

static int parse_u64(const char *s, int64_t *out) {
    if (!s || !*s) return 0;
    int64_t v = 0;
    for (const unsigned char *p = (const unsigned char *)s; *p; p++) {
        if (*p < '0' || *p > '9') return 0;
        v = v * 10 + (*p - '0');
    }
    *out = v;
    return 1;
}

static int cmp_i64(const void *a, const void *b) {
    int64_t x = *(const int64_t *)a;
    int64_t y = *(const int64_t *)b;
    return (x > y) - (x < y);
}

static int cmp_service(const void *a, const void *b) {
    const Service *x = (const Service *)a;
    const Service *y = (const Service *)b;
    if (x->errors != y->errors) return (x->errors < y->errors) ? 1 : -1;
    if (x->p95_ms != y->p95_ms) return (x->p95_ms < y->p95_ms) ? 1 : -1;
    return strcmp(x->name, y->name);
}

static char *read_line(FILE *fp, char **buf, size_t *cap) {
    size_t len = 0;
    int ch;
    while ((ch = fgetc(fp)) != EOF) {
        if (len + 2 > *cap) {
            *cap = *cap ? (*cap * 2) : 256;
            *buf = (char *)realloc(*buf, *cap);
        }
        (*buf)[len++] = (char)ch;
        if (ch == '\n') break;
    }
    if (len == 0) return NULL;
    (*buf)[len] = '\0';
    return *buf;
}

static void print_json_str(const char *s) {
    putchar('"');
    for (const unsigned char *p = (const unsigned char *)s; *p; p++) {
        if (*p == '"' || *p == '\\') printf("\\%c", *p);
        else if (*p == '\b') fputs("\\b", stdout);
        else if (*p == '\f') fputs("\\f", stdout);
        else if (*p == '\n') fputs("\\n", stdout);
        else if (*p == '\r') fputs("\\r", stdout);
        else if (*p == '\t') fputs("\\t", stdout);
        else if (*p < 0x20) printf("\\u%04x", *p);
        else putchar(*p);
    }
    putchar('"');
}

static Service *find_or_add(Service **arr, size_t *len, size_t *cap, const char *name) {
    for (size_t i = 0; i < *len; i++) {
        if (strcmp((*arr)[i].name, name) == 0) return &(*arr)[i];
    }
    if (*len == *cap) {
        *cap = *cap ? (*cap * 2) : 8;
        *arr = (Service *)realloc(*arr, *cap * sizeof(Service));
    }
    Service *s = &(*arr)[(*len)++];
    memset(s, 0, sizeof(*s));
    size_t nlen = strlen(name);
    s->name = (char *)malloc(nlen + 1);
    memcpy(s->name, name, nlen + 1);
    return s;
}

int main(void) {
    char *line = NULL;
    size_t line_cap = 0;
    int header_seen = 0;
    int64_t matched = 0, filtered = 0, malformed = 0;
    Service *svcs = NULL;
    size_t nsvcs = 0, csvcs = 0;

    while (read_line(stdin, &line, &line_cap)) {
        char *p = line;
        while (*p && isspace((unsigned char)*p)) p++;
        size_t len = strlen(p);
        while (len > 0 && isspace((unsigned char)p[len - 1])) p[--len] = '\0';
        if (len == 0 || p[0] == '#') continue;
        if (!header_seen && strcmp(p, "ts,env,service,path,status,latency_ms,bytes") == 0) {
            header_seen = 1;
            continue;
        }

        char *fields[8];
        int nf = 0;
        char *cur = p;
        while (nf < 8) {
            fields[nf++] = cur;
            char *comma = strchr(cur, ',');
            if (!comma) break;
            *comma = '\0';
            cur = comma + 1;
        }

        int64_t ts = 0, status = 0, lat = 0, nbytes = 0;
        if (nf != 7 || !parse_u64(fields[0], &ts) || !*fields[1] || !*fields[2] || !*fields[3] ||
            !parse_u64(fields[4], &status) || status < 100 || status > 599 ||
            !parse_u64(fields[5], &lat) || !parse_u64(fields[6], &nbytes)) {
            malformed++;
            continue;
        }
        if (strcmp(fields[1], "prod") != 0 || strcmp(fields[3], "/health") == 0) {
            filtered++;
            continue;
        }

        matched++;
        Service *s = find_or_add(&svcs, &nsvcs, &csvcs, fields[2]);
        if ((size_t)s->count == s->lat_cap) {
            s->lat_cap = s->lat_cap ? (s->lat_cap * 2) : 16;
            s->lats = (int64_t *)realloc(s->lats, s->lat_cap * sizeof(int64_t));
        }
        s->lats[s->count++] = lat;
        if (status >= 500) s->errors++;
        s->bytes += nbytes;
        s->sum_lat += lat;
    }

    for (size_t i = 0; i < nsvcs; i++) {
        Service *s = &svcs[i];
        qsort(s->lats, (size_t)s->count, sizeof(int64_t), cmp_i64);
        int64_t idx = (95 * s->count + 99) / 100 - 1;
        if (idx < 0) idx = 0;
        if (idx >= s->count) idx = s->count - 1;
        s->min_ms = s->lats[0];
        s->avg_ms = s->sum_lat / s->count;
        s->p95_ms = s->lats[idx];
        s->max_ms = s->lats[s->count - 1];
    }
    qsort(svcs, nsvcs, sizeof(Service), cmp_service);

    printf("RESULT={\"matched\":%lld,\"filtered\":%lld,\"malformed\":%lld,\"services\":[",
           (long long)matched, (long long)filtered, (long long)malformed);
    for (size_t i = 0; i < nsvcs; i++) {
        Service *s = &svcs[i];
        printf("%s{\"service\":", i ? "," : "");
        print_json_str(s->name);
        printf(",\"count\":%lld,\"errors\":%lld,\"bytes\":%lld,"
               "\"min_ms\":%lld,\"avg_ms\":%lld,\"p95_ms\":%lld,\"max_ms\":%lld}",
               (long long)s->count, (long long)s->errors,
               (long long)s->bytes, (long long)s->min_ms, (long long)s->avg_ms,
               (long long)s->p95_ms, (long long)s->max_ms);
        free(s->name);
        free(s->lats);
    }
    printf("]}\n");
    free(line);
    free(svcs);
    return 0;
}
