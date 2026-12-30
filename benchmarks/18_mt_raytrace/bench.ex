defmodule Bench do
  import Bitwise

  @width 1024
  @height 1024
  @aa 4
  @inv_aa 1.0 / (@aa * @aa)
  @threads 16

  @compile {:inline,
            hit_sphere: 17,
            shadow_sphere: 11,
            clamp01: 1}

  defp clamp01(v) when v > 1.0, do: 1.0
  defp clamp01(v) when v < 0.0, do: 0.0
  defp clamp01(v), do: v

  defp hit_sphere(
         rox, roy, roz, rdx, rdy, rdz,
         cx, cy, cz, rad, inv_rad, cr, cg, cb, refl,
         best_t, best
       ) do
    ocx = rox - cx
    ocy = roy - cy
    ocz = roz - cz
    b = ocx * rdx + ocy * rdy + ocz * rdz
    c = ocx * ocx + ocy * ocy + ocz * ocz - rad * rad
    disc = b * b - c

    if disc > 0.0 do
      s = :math.sqrt(disc)
      t = -b - s
      t = if t < 1.0e-4, do: -b + s, else: t

      if t > 1.0e-4 and t < best_t do
        nx = (rox + rdx * t - cx) * inv_rad
        ny = (roy + rdy * t - cy) * inv_rad
        nz = (roz + rdz * t - cz) * inv_rad
        {t, {nx, ny, nz, cr, cg, cb, refl}}
      else
        {best_t, best}
      end
    else
      {best_t, best}
    end
  end

  defp intersect_scene(rox, roy, roz, rdx, rdy, rdz) do
    {bt, best} = hit_sphere(rox, roy, roz, rdx, rdy, rdz, 0.0, 0.0, -4.5, 1.0, 1.0, 0.90, 0.25, 0.20, 0.35, 1.0e30, nil)
    {bt, best} = hit_sphere(rox, roy, roz, rdx, rdy, rdz, -2.1, -0.2, -5.2, 0.8, 1.25, 0.20, 0.85, 0.30, 0.25, bt, best)
    {bt, best} = hit_sphere(rox, roy, roz, rdx, rdy, rdz, 2.0, 0.1, -5.0, 0.9, 1.0 / 0.9, 0.20, 0.45, 0.95, 0.45, bt, best)
    {bt, best} = hit_sphere(rox, roy, roz, rdx, rdy, rdz, -0.8, 1.2, -6.2, 0.7, 1.0 / 0.7, 0.95, 0.85, 0.20, 0.30, bt, best)
    {bt, best} = hit_sphere(rox, roy, roz, rdx, rdy, rdz, 1.1, -0.4, -3.2, 0.45, 1.0 / 0.45, 0.85, 0.30, 0.90, 0.50, bt, best)
    {bt, best} = hit_sphere(rox, roy, roz, rdx, rdy, rdz, -1.2, -0.55, -3.4, 0.35, 1.0 / 0.35, 0.25, 0.90, 0.90, 0.40, bt, best)

    if rdy < -1.0e-6 or rdy > 1.0e-6 do
      t = (-1.0 - roy) / rdy

      if t > 1.0e-4 and t < bt do
        px = rox + rdx * t
        pz = roz + rdz * t
        chk = band(floor(px * 1.5) + floor(pz * 1.5), 1)

        if chk != 0 do
          {t, {0.0, 1.0, 0.0, 0.85, 0.85, 0.85, 0.20}}
        else
          {t, {0.0, 1.0, 0.0, 0.20, 0.22, 0.26, 0.20}}
        end
      else
        {bt, best}
      end
    else
      {bt, best}
    end
  end

  defp shadow_sphere(px, py, pz, ldx, ldy, ldz, max_d, cx, cy, cz, r2) do
    ocx = px - cx
    ocy = py - cy
    ocz = pz - cz
    b = ocx * ldx + ocy * ldy + ocz * ldz
    c = ocx * ocx + ocy * ocy + ocz * ocz - r2
    disc = b * b - c

    if disc > 0.0 do
      t = -b - :math.sqrt(disc)
      t > 1.0e-4 and t < max_d
    else
      false
    end
  end

  defp in_shadow(px, py, pz, ldx, ldy, ldz, max_d) do
    shadow_sphere(px, py, pz, ldx, ldy, ldz, max_d, 0.0, 0.0, -4.5, 1.0) or
      shadow_sphere(px, py, pz, ldx, ldy, ldz, max_d, -2.1, -0.2, -5.2, 0.64) or
      shadow_sphere(px, py, pz, ldx, ldy, ldz, max_d, 2.0, 0.1, -5.0, 0.81) or
      shadow_sphere(px, py, pz, ldx, ldy, ldz, max_d, -0.8, 1.2, -6.2, 0.49) or
      shadow_sphere(px, py, pz, ldx, ldy, ldz, max_d, 1.1, -0.4, -3.2, 0.2025) or
      shadow_sphere(px, py, pz, ldx, ldy, ldz, max_d, -1.2, -0.55, -3.4, 0.1225)
  end

  defp trace_bounce(4, _rox, _roy, _roz, _rdx, _rdy, _rdz, _w, ar, ag, ab), do: {ar, ag, ab}

  defp trace_bounce(bounce, rox, roy, roz, rdx, rdy, rdz, weight, ar, ag, ab) do
    case intersect_scene(rox, roy, roz, rdx, rdy, rdz) do
      {_t, nil} ->
        sky = 0.5 * (rdy + 1.0)
        {ar + (0.15 + 0.35 * sky) * weight, ag + (0.25 + 0.45 * sky) * weight, ab + (0.45 + 0.50 * sky) * weight}

      {t, {nx, ny, nz, cr, cg, cb, refl}} ->
        px = rox + rdx * t
        py = roy + rdy * t
        pz = roz + rdz * t
        tlx = 4.0 - px
        tly = 6.0 - py
        tlz = -1.0 - pz
        ldist = :math.sqrt(tlx * tlx + tly * tly + tlz * tlz)
        inv_ld = 1.0 / ldist
        ldx = tlx * inv_ld
        ldy = tly * inv_ld
        ldz = tlz * inv_ld

        spx = px + nx * 1.0e-4
        spy = py + ny * 1.0e-4
        spz = pz + nz * 1.0e-4

        {diff, spec} =
          if in_shadow(spx, spy, spz, ldx, ldy, ldz, ldist) do
            {0.0, 0.0}
          else
            ndl = nx * ldx + ny * ldy + nz * ldz

            if ndl > 0.0 do
              hx = ldx - rdx
              hy = ldy - rdy
              hz = ldz - rdz
              inv_h = 1.0 / :math.sqrt(hx * hx + hy * hy + hz * hz)
              ndh = nx * (hx * inv_h) + ny * (hy * inv_h) + nz * (hz * inv_h)

              if ndh > 0.0 do
                p2 = ndh * ndh
                p4 = p2 * p2
                p8 = p4 * p4
                p16 = p8 * p8
                {ndl, p16 * p16 * 0.6}
              else
                {ndl, 0.0}
              end
            else
              {0.0, 0.0}
            end
          end

        shade = 0.14 + 0.86 * diff
        k = weight * (1.0 - refl)
        ar2 = ar + (cr * shade + spec) * k
        ag2 = ag + (cg * shade + spec) * k
        ab2 = ab + (cb * shade + spec) * k
        w2 = weight * refl

        if w2 < 0.01 do
          {ar2, ag2, ab2}
        else
          rdn2 = 2.0 * (rdx * nx + rdy * ny + rdz * nz)
          rx = rdx - nx * rdn2
          ry = rdy - ny * rdn2
          rz = rdz - nz * rdn2
          inv_r = 1.0 / :math.sqrt(rx * rx + ry * ry + rz * rz)
          trace_bounce(bounce + 1, spx, spy, spz, rx * inv_r, ry * inv_r, rz * inv_r, w2, ar2, ag2, ab2)
        end
    end
  end

  defp aa_x(@aa, _x, _v, pr, pg, pb), do: {pr, pg, pb}

  defp aa_x(sx, x, v, pr, pg, pb) do
    u = 2.0 * (x + (sx + 0.5) / @aa) / @width - 1.0
    inv = 1.0 / :math.sqrt(u * u + v * v + 2.56)
    {cr, cg, cb} = trace_bounce(0, 0.0, 0.35, 1.2, u * inv, v * inv, -1.6 * inv, 1.0, 0.0, 0.0, 0.0)
    aa_x(sx + 1, x, v, pr + clamp01(cr), pg + clamp01(cg), pb + clamp01(cb))
  end

  defp aa_y(@aa, _x, _y, pr, pg, pb), do: {pr, pg, pb}

  defp aa_y(sy, x, y, pr, pg, pb) do
    v = 1.0 - 2.0 * (y + (sy + 0.5) / @aa) / @height
    {pr2, pg2, pb2} = aa_x(0, x, v, pr, pg, pb)
    aa_y(sy + 1, x, y, pr2, pg2, pb2)
  end

  defp row_loop(@width, _y, rr, rg, rb), do: {rr, rg, rb}

  defp row_loop(x, y, rr, rg, rb) do
    {pr, pg, pb} = aa_y(0, x, y, 0.0, 0.0, 0.0)
    row_loop(x + 1, y, rr + pr * @inv_aa, rg + pg * @inv_aa, rb + pb * @inv_aa)
  end

  defp worker_loop(y, acc) when y >= @height, do: acc

  defp worker_loop(y, acc) do
    {rr, rg, rb} = row_loop(0, y, 0.0, 0.0, 0.0)
    worker_loop(y + @threads, [{y, rr, rg, rb} | acc])
  end

  def main do
    rows =
      0..(@threads - 1)
      |> Enum.map(fn tid -> Task.async(fn -> worker_loop(tid, []) end) end)
      |> Task.await_many(:infinity)
      |> List.flatten()
      |> Enum.sort_by(&elem(&1, 0))

    {sum_r, sum_g, sum_b} =
      Enum.reduce(rows, {0.0, 0.0, 0.0}, fn {_y, rr, rg, rb}, {sr, sg, sb} ->
        {sr + rr, sg + rg, sb + rb}
      end)

    qr = trunc(sum_r * 100.0 + 0.5)
    qg = trunc(sum_g * 100.0 + 0.5)
    qb = trunc(sum_b * 100.0 + 0.5)
    IO.puts("RESULT=#{qr}:#{qg}:#{qb}")
  end
end
