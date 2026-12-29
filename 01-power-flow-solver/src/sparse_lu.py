import heapq


def min_degree_order(ybus, active_buses):
    # 构建活动节点无向邻接表并初始化最小度优先队列
    active = set(active_buses)
    adj = {i: (set(ybus[i]) & active) - {i} for i in active}
    heap = [(len(adj[i]), i) for i in active]
    heapq.heapify(heap)

    # Tinney-2 动态最小度排序：依次消去度数最小节点并维护惰性堆
    done = set()
    order = []
    while heap:
        deg, u = heapq.heappop(heap)
        if u in done or deg != len(adj[u]):
            continue

        done.add(u)
        order.append(u)
        nbrs = adj[u]

        # 模拟消元过程：移除节点 u 并将其邻居两两互连以更新度数
        for v in nbrs:
            adj[v].discard(u)
            adj[v].update(nbrs)
            adj[v].discard(v)
            heapq.heappush(heap, (len(adj[v]), v))

    return order


def lu_factor(rows, in_place=True, piv_tol=1e-14):
    # 准备工作矩阵并建立各列非零行索引 cols
    work = rows if in_place else [dict(r) for r in rows]
    n = len(work)

    cols = [set() for _ in range(n)]
    for i in range(n):
        for j in work[i]:
            if j != i:
                cols[j].add(i)

    # 初始化下三角 L、上三角 U 及主对角元容器
    L_rows = [[] for _ in range(n)]
    U_rows = [None] * n
    diag = [0.0] * n

    for k in range(n):
        # 提取第 k 步主元并检查矩阵奇异性
        row_k = work[k]
        piv = row_k.pop(k, 0.0)
        if abs(piv) < piv_tol:
            raise ValueError(f"稀疏 LU 分解失败：第 {k} 步主元过小或为零 ({piv:.3e})，矩阵奇异")
        diag[k] = piv
        U_rows[k] = row_k

        # 将主元行从列索引中移除，若第 k 列无待消行则直接跳过
        u_items = list(row_k.items())
        for j, _ in u_items:
            cols[j].discard(k)

        ck = cols[k]
        cols[k] = None
        if not ck:
            continue

        # 仅遍历第 k 列非零行执行稀疏消元并同步登记新注入元
        inv_piv = 1.0 / piv
        for i in ck:
            row_i = work[i]
            fac = row_i.pop(k) * inv_piv
            if fac == 0.0:
                continue
            L_rows[i].append((k, fac))

            for j, uj in u_items:
                if j in row_i:
                    row_i[j] -= fac * uj
                else:
                    row_i[j] = -fac * uj
                    cols[j].add(i)

    return L_rows, U_rows, diag


def lu_solve(L_rows, U_rows, diag, b):
    # 稀疏前代求解 Ly = b
    n = len(b)
    y = list(b)
    for i in range(n):
        for j, lij in L_rows[i]:
            y[i] -= lij * y[j]

    # 稀疏回代求解 Ux = y
    x = [0.0] * n
    for i in range(n - 1, -1, -1):
        s = y[i]
        for j, uij in U_rows[i].items():
            s -= uij * x[j]
        x[i] = s / diag[i]

    return x


# 封装稀疏 LU 分解与求解接口以直接解 Ax = b
def solve_sparse(rows, b, in_place=False):
    L_rows, U_rows, diag = lu_factor(rows, in_place=in_place)
    return lu_solve(L_rows, U_rows, diag, b)


# 独立自检：求解 3×3 稀疏方程组验证正确性
if __name__ == "__main__":
    A = [{0: 4.0, 1: 1.0}, {0: 1.0, 1: 5.0, 2: 2.0}, {1: 2.0, 2: 6.0}]
    b = [6.0, 17.0, 22.0]
    print("测试解:", [round(v, 10) for v in solve_sparse(A, b)])
