// seen.cpp (v8.2): which plants can be seen at all from where the camera goes (seen.py).
//
// From every eye the plants are taken from near to far. Each covers a patch of a picture of directions (AZ x EL cells) and lets
// some of what is behind it through, row by row as open as its picture is (`rows`). A plant's `best` is the largest share of it that
// was still to be seen from any eye. The ground hides too: along every direction its horizon grows with the distance.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <vector>

static const int AZ = 1440, EL = 200, ROWS = 16, RINGS = 160;
static const float EL0 = -0.6f, DEL = 1.6f / EL; // slopes (rise over run), not angles
static const float STEP = 6.0f;

extern "C" void seen(int n, const float *x, const float *y, const float *z, const float *h, const float *w, const int32_t *pic, const float *rows, int eyes,
		const float *ex, const float *ey, const float *ez, float gx0, float gz0, float gs, int nx, int nz, const float *ground, float reach, float *best) {
	std::vector<std::pair<float, int>> order;
	std::vector<float> through(AZ * EL), horizon(AZ * RINGS);
	for (int e = 0; e < eyes; e++) {
		order.clear();
		for (int i = 0; i < n; i++) {
			float dx = x[i] - ex[e], dz = z[i] - ez[e], d = std::sqrt(dx * dx + dz * dz);
			if (d < reach) order.push_back({d, i});
		}
		std::sort(order.begin(), order.end());
		std::fill(through.begin(), through.end(), 1.0f);
		for (int a = 0; a < AZ; a++) {
			float c = std::cos((a + 0.5f) * 6.2831853f / AZ), s = std::sin((a + 0.5f) * 6.2831853f / AZ), top = -9.0f;
			for (int r = 0; r < RINGS; r++) {
				float d = (r + 1) * STEP, fx = (ex[e] + c * d - gx0) / gs, fz = (ez[e] + s * d - gz0) / gs;
				if (fx >= 0 && fz >= 0 && fx < nx - 1 && fz < nz - 1) {
					int i = int(fx), k = int(fz);
					float u = fx - i, v = fz - k;
					const float *g = ground + k * nx + i;
					float y0 = (g[0] * (1 - u) + g[1] * u) * (1 - v) + (g[nx] * (1 - u) + g[nx + 1] * u) * v;
					top = std::max(top, (y0 - ey[e]) / d);
				}
				horizon[a * RINGS + r] = top;
			}
		}
		for (auto &o : order) {
			float d = std::max(o.first, 3.0f);
			int i = o.second;
			float mid = std::atan2(z[i] - ez[e], x[i] - ex[e]) * AZ / 6.2831853f, half = std::max(0.5f, w[i] * 0.5f / d * AZ / 6.2831853f);
			int a0 = int(std::floor(mid - half + 0.5f)), a1 = std::max(a0 + 1, int(std::floor(mid + half + 0.5f)));
			float lo = (y[i] - ey[e]) / d, hi = (y[i] + h[i] - ey[e]) / d;
			int e0 = std::max(0, int((lo - EL0) / DEL)), e1 = std::min(EL, std::max(int((lo - EL0) / DEL) + 1, int((hi - EL0) / DEL + 0.5f)));
			int ring = std::min(RINGS - 1, int(d / STEP) - 1);
			const float *open = rows + pic[i] * ROWS;
			float sum = 0.0f, all = 0.0f;
			for (int a = a0; a < a1; a++) {
				int b = ((a % AZ) + AZ) % AZ;
				float hor = ring >= 0 ? horizon[b * RINGS + ring] : -9.0f;
				float *t = &through[b * EL];
				for (int k = e0; k < e1; k++) {
					float s = EL0 + (k + 0.5f) * DEL;
					int row = std::min(ROWS - 1, std::max(0, int((s - lo) / std::max(hi - lo, 1e-4f) * ROWS)));
					float cover = open[row];
					all += cover;
					if (s < hor) continue;
					sum += cover * t[k];
					t[k] *= 1.0f - cover;
				}
			}
			if (all > 0.0f) best[i] = std::max(best[i], sum / all);
		}
	}
}
