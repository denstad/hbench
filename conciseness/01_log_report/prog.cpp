#include <algorithm>
#include <cctype>
#include <cstdint>
#include <cstdio>
#include <iostream>
#include <map>
#include <string>
#include <vector>

struct Acc {
    int64_t errors = 0;
    int64_t bytes = 0;
    std::vector<int64_t> lats;
};

struct Row {
    std::string service;
    int64_t count, errors, bytes, min_ms, avg_ms, p95_ms, max_ms;
};

static bool parse_u64(const std::string &s, int64_t &out) {
    if (s.empty()) return false;
    int64_t v = 0;
    for (unsigned char c : s) {
        if (c < '0' || c > '9') return false;
        v = v * 10 + (c - '0');
    }
    out = v;
    return true;
}

static std::string trim(const std::string &s) {
    size_t a = 0, b = s.size();
    while (a < b && std::isspace(static_cast<unsigned char>(s[a]))) a++;
    while (b > a && std::isspace(static_cast<unsigned char>(s[b - 1]))) b--;
    return s.substr(a, b - a);
}

static std::string escape_json(const std::string &s) {
    std::string out = "\"";
    for (unsigned char c : s) {
        if (c == '"' || c == '\\') { out.push_back('\\'); out.push_back(static_cast<char>(c)); }
        else if (c == '\b') out += "\\b";
        else if (c == '\f') out += "\\f";
        else if (c == '\n') out += "\\n";
        else if (c == '\r') out += "\\r";
        else if (c == '\t') out += "\\t";
        else if (c < 0x20) {
            char buf[8];
            std::snprintf(buf, sizeof(buf), "\\u%04x", c);
            out += buf;
        } else {
            out.push_back(static_cast<char>(c));
        }
    }
    out.push_back('"');
    return out;
}

int main() {
    std::string raw;
    bool header_seen = false;
    int64_t matched = 0, filtered = 0, malformed = 0;
    std::map<std::string, Acc> groups;

    while (std::getline(std::cin, raw)) {
        std::string line = trim(raw);
        if (line.empty() || line[0] == '#') continue;
        if (!header_seen && line == "ts,env,service,path,status,latency_ms,bytes") {
            header_seen = true;
            continue;
        }

        std::vector<std::string> parts;
        size_t start = 0;
        while (true) {
            size_t pos = line.find(',', start);
            if (pos == std::string::npos) {
                parts.push_back(line.substr(start));
                break;
            }
            parts.push_back(line.substr(start, pos - start));
            start = pos + 1;
        }

        int64_t ts = 0, status = 0, lat = 0, nbytes = 0;
        if (parts.size() != 7 || !parse_u64(parts[0], ts) || parts[1].empty() ||
            parts[2].empty() || parts[3].empty() || !parse_u64(parts[4], status) ||
            status < 100 || status > 599 || !parse_u64(parts[5], lat) || !parse_u64(parts[6], nbytes)) {
            malformed++;
            continue;
        }
        if (parts[1] != "prod" || parts[3] == "/health") {
            filtered++;
            continue;
        }

        matched++;
        auto &g = groups[parts[2]];
        if (status >= 500) g.errors++;
        g.bytes += nbytes;
        g.lats.push_back(lat);
    }

    std::vector<Row> rows;
    for (auto &[name, g] : groups) {
        std::sort(g.lats.begin(), g.lats.end());
        int64_t cnt = static_cast<int64_t>(g.lats.size());
        int64_t sum = 0;
        for (int64_t v : g.lats) sum += v;
        int64_t idx = std::clamp<int64_t>((95 * cnt + 99) / 100 - 1, 0, cnt - 1);
        rows.push_back({name, cnt, g.errors, g.bytes, g.lats.front(), sum / cnt, g.lats[idx], g.lats.back()});
    }

    std::sort(rows.begin(), rows.end(), [](const Row &a, const Row &b) {
        if (a.errors != b.errors) return a.errors > b.errors;
        if (a.p95_ms != b.p95_ms) return a.p95_ms > b.p95_ms;
        return a.service < b.service;
    });

    std::cout << "RESULT={\"matched\":" << matched << ",\"filtered\":" << filtered
              << ",\"malformed\":" << malformed << ",\"services\":[";
    for (size_t i = 0; i < rows.size(); i++) {
        const auto &r = rows[i];
        if (i > 0) std::cout << ',';
        std::cout << "{\"service\":" << escape_json(r.service) << ",\"count\":" << r.count
                  << ",\"errors\":" << r.errors << ",\"bytes\":" << r.bytes
                  << ",\"min_ms\":" << r.min_ms << ",\"avg_ms\":" << r.avg_ms
                  << ",\"p95_ms\":" << r.p95_ms << ",\"max_ms\":" << r.max_ms << '}';
    }
    std::cout << "]}\n";
    return 0;
}
