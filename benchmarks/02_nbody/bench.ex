defmodule Bench do
  @pi 3.141592653589793
  @solar 4.0 * @pi * @pi
  @days 365.24

  @m0 @solar
  @m1 0.000954791938424326609 * @solar
  @m2 0.000285885980666130812 * @solar
  @m3 0.0000436624404335156298 * @solar
  @m4 0.0000515138902046611451 * @solar

  @dt 0.01

  defp advance(
         0,
         x0, y0, z0, vx0, vy0, vz0,
         x1, y1, z1, vx1, vy1, vz1,
         x2, y2, z2, vx2, vy2, vz2,
         x3, y3, z3, vx3, vy3, vz3,
         x4, y4, z4, vx4, vy4, vz4
       ) do
    {
      {x0, y0, z0, vx0, vy0, vz0, @m0},
      {x1, y1, z1, vx1, vy1, vz1, @m1},
      {x2, y2, z2, vx2, vy2, vz2, @m2},
      {x3, y3, z3, vx3, vy3, vz3, @m3},
      {x4, y4, z4, vx4, vy4, vz4, @m4}
    }
  end

  defp advance(
         n,
         x0, y0, z0, vx0, vy0, vz0,
         x1, y1, z1, vx1, vy1, vz1,
         x2, y2, z2, vx2, vy2, vz2,
         x3, y3, z3, vx3, vy3, vz3,
         x4, y4, z4, vx4, vy4, vz4
       ) do
    # Pair (0, 1)
    dx = x0 - x1
    dy = y0 - y1
    dz = z0 - z1
    d2 = dx * dx + dy * dy + dz * dz
    mag = @dt / (d2 * :math.sqrt(d2))
    m_j = @m1 * mag
    m_i = @m0 * mag
    vx0 = vx0 - dx * m_j
    vy0 = vy0 - dy * m_j
    vz0 = vz0 - dz * m_j
    vx1 = vx1 + dx * m_i
    vy1 = vy1 + dy * m_i
    vz1 = vz1 + dz * m_i

    # Pair (0, 2)
    dx = x0 - x2
    dy = y0 - y2
    dz = z0 - z2
    d2 = dx * dx + dy * dy + dz * dz
    mag = @dt / (d2 * :math.sqrt(d2))
    m_j = @m2 * mag
    m_i = @m0 * mag
    vx0 = vx0 - dx * m_j
    vy0 = vy0 - dy * m_j
    vz0 = vz0 - dz * m_j
    vx2 = vx2 + dx * m_i
    vy2 = vy2 + dy * m_i
    vz2 = vz2 + dz * m_i

    # Pair (0, 3)
    dx = x0 - x3
    dy = y0 - y3
    dz = z0 - z3
    d2 = dx * dx + dy * dy + dz * dz
    mag = @dt / (d2 * :math.sqrt(d2))
    m_j = @m3 * mag
    m_i = @m0 * mag
    vx0 = vx0 - dx * m_j
    vy0 = vy0 - dy * m_j
    vz0 = vz0 - dz * m_j
    vx3 = vx3 + dx * m_i
    vy3 = vy3 + dy * m_i
    vz3 = vz3 + dz * m_i

    # Pair (0, 4)
    dx = x0 - x4
    dy = y0 - y4
    dz = z0 - z4
    d2 = dx * dx + dy * dy + dz * dz
    mag = @dt / (d2 * :math.sqrt(d2))
    m_j = @m4 * mag
    m_i = @m0 * mag
    vx0 = vx0 - dx * m_j
    vy0 = vy0 - dy * m_j
    vz0 = vz0 - dz * m_j
    vx4 = vx4 + dx * m_i
    vy4 = vy4 + dy * m_i
    vz4 = vz4 + dz * m_i

    # Pair (1, 2)
    dx = x1 - x2
    dy = y1 - y2
    dz = z1 - z2
    d2 = dx * dx + dy * dy + dz * dz
    mag = @dt / (d2 * :math.sqrt(d2))
    m_j = @m2 * mag
    m_i = @m1 * mag
    vx1 = vx1 - dx * m_j
    vy1 = vy1 - dy * m_j
    vz1 = vz1 - dz * m_j
    vx2 = vx2 + dx * m_i
    vy2 = vy2 + dy * m_i
    vz2 = vz2 + dz * m_i

    # Pair (1, 3)
    dx = x1 - x3
    dy = y1 - y3
    dz = z1 - z3
    d2 = dx * dx + dy * dy + dz * dz
    mag = @dt / (d2 * :math.sqrt(d2))
    m_j = @m3 * mag
    m_i = @m1 * mag
    vx1 = vx1 - dx * m_j
    vy1 = vy1 - dy * m_j
    vz1 = vz1 - dz * m_j
    vx3 = vx3 + dx * m_i
    vy3 = vy3 + dy * m_i
    vz3 = vz3 + dz * m_i

    # Pair (1, 4)
    dx = x1 - x4
    dy = y1 - y4
    dz = z1 - z4
    d2 = dx * dx + dy * dy + dz * dz
    mag = @dt / (d2 * :math.sqrt(d2))
    m_j = @m4 * mag
    m_i = @m1 * mag
    vx1 = vx1 - dx * m_j
    vy1 = vy1 - dy * m_j
    vz1 = vz1 - dz * m_j
    vx4 = vx4 + dx * m_i
    vy4 = vy4 + dy * m_i
    vz4 = vz4 + dz * m_i

    # Pair (2, 3)
    dx = x2 - x3
    dy = y2 - y3
    dz = z2 - z3
    d2 = dx * dx + dy * dy + dz * dz
    mag = @dt / (d2 * :math.sqrt(d2))
    m_j = @m3 * mag
    m_i = @m2 * mag
    vx2 = vx2 - dx * m_j
    vy2 = vy2 - dy * m_j
    vz2 = vz2 - dz * m_j
    vx3 = vx3 + dx * m_i
    vy3 = vy3 + dy * m_i
    vz3 = vz3 + dz * m_i

    # Pair (2, 4)
    dx = x2 - x4
    dy = y2 - y4
    dz = z2 - z4
    d2 = dx * dx + dy * dy + dz * dz
    mag = @dt / (d2 * :math.sqrt(d2))
    m_j = @m4 * mag
    m_i = @m2 * mag
    vx2 = vx2 - dx * m_j
    vy2 = vy2 - dy * m_j
    vz2 = vz2 - dz * m_j
    vx4 = vx4 + dx * m_i
    vy4 = vy4 + dy * m_i
    vz4 = vz4 + dz * m_i

    # Pair (3, 4)
    dx = x3 - x4
    dy = y3 - y4
    dz = z3 - z4
    d2 = dx * dx + dy * dy + dz * dz
    mag = @dt / (d2 * :math.sqrt(d2))
    m_j = @m4 * mag
    m_i = @m3 * mag
    vx3 = vx3 - dx * m_j
    vy3 = vy3 - dy * m_j
    vz3 = vz3 - dz * m_j
    vx4 = vx4 + dx * m_i
    vy4 = vy4 + dy * m_i
    vz4 = vz4 + dz * m_i

    advance(
      n - 1,
      x0 + vx0 * @dt, y0 + vy0 * @dt, z0 + vz0 * @dt, vx0, vy0, vz0,
      x1 + vx1 * @dt, y1 + vy1 * @dt, z1 + vz1 * @dt, vx1, vy1, vz1,
      x2 + vx2 * @dt, y2 + vy2 * @dt, z2 + vz2 * @dt, vx2, vy2, vz2,
      x3 + vx3 * @dt, y3 + vy3 * @dt, z3 + vz3 * @dt, vx3, vy3, vz3,
      x4 + vx4 * @dt, y4 + vy4 * @dt, z4 + vz4 * @dt, vx4, vy4, vz4
    )
  end

  defp energy(bodies) do
    n = tuple_size(bodies)

    Enum.reduce(0..(n - 1), 0.0, fn i, acc ->
      {xi, yi, zi, vxi, vyi, vzi, mi} = elem(bodies, i)
      acc = acc + 0.5 * mi * (vxi * vxi + vyi * vyi + vzi * vzi)

      if i + 1 < n do
        Enum.reduce((i + 1)..(n - 1), acc, fn j, a2 ->
          {xj, yj, zj, _vxj, _vyj, _vzj, mj} = elem(bodies, j)
          dx = xi - xj
          dy = yi - yj
          dz = zi - zj
          a2 - mi * mj / :math.sqrt(dx * dx + dy * dy + dz * dz)
        end)
      else
        acc
      end
    end)
  end

  def main do
    x1 = 4.8414314424647209
    y1 = -1.16032004402742839
    z1 = -0.103622044471123109
    vx1 = 0.00166007664274403694 * @days
    vy1 = 0.00769901118419740425 * @days
    vz1 = -0.0000690460016972063023 * @days

    x2 = 8.34336671824457987
    y2 = 4.12479856412430479
    z2 = -0.403523417114321381
    vx2 = -0.00276742510726862411 * @days
    vy2 = 0.00499852801234917238 * @days
    vz2 = 0.0000230417297573763929 * @days

    x3 = 12.894369562139131
    y3 = -15.1111514016986312
    z3 = -0.223307578892655734
    vx3 = 0.00296460137564761618 * @days
    vy3 = 0.0023784717395948095 * @days
    vz3 = -0.0000296589568540237556 * @days

    x4 = 15.3796971148509165
    y4 = -25.9193146099879641
    z4 = 0.179258772950371181
    vx4 = 0.00268067772490389322 * @days
    vy4 = 0.00162824170038242295 * @days
    vz4 = -0.000095159225451971587 * @days

    px = vx1 * @m1 + vx2 * @m2 + vx3 * @m3 + vx4 * @m4
    py = vy1 * @m1 + vy2 * @m2 + vy3 * @m3 + vy4 * @m4
    pz = vz1 * @m1 + vz2 * @m2 + vz3 * @m3 + vz4 * @m4
    vx0 = -px / @solar
    vy0 = -py / @solar
    vz0 = -pz / @solar

    bodies =
      advance(
        20_000_000,
        0.0, 0.0, 0.0, vx0, vy0, vz0,
        x1, y1, z1, vx1, vy1, vz1,
        x2, y2, z2, vx2, vy2, vz2,
        x3, y3, z3, vx3, vy3, vz3,
        x4, y4, z4, vx4, vy4, vz4
      )

    e = energy(bodies)
    scaled = trunc(e * 1_000_000_000.0 + if(e < 0.0, do: -0.5, else: 0.5))
    IO.puts("RESULT=#{scaled}")
  end
end
