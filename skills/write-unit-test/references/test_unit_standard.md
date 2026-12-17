# 单元测试编写规范

> 面向研发人员：说明 `run_test_pipeline.py` 覆盖率收集管道的测试分类规则，以及如何编写**会被管道计入覆盖率**的单元测试。

---

## 1. 概述

### 1.1 覆盖率为什么一直是 0%？

覆盖率管道 (`run_test_pipeline.py`) 通过静态代码分析自动区分"单元测试"和"集成测试"，**只运行单元测试**来收集 JaCoCo 覆盖率数据。如果你写的测试被管道判定为"集成测试"，就不会被运行，自然没有覆盖率。

**核心原因**：管道检测到 `@SpringBootTest`、`@DataJpaTest`、`@WebMvcTest` 等 Spring 注解后，会将该测试类标记为"集成测试"并排除。

### 1.2 管道做了什么？

```
src/test/java/*.java
        │
        ▼
  扫描每个 .java 文件，检查源码文本
        │
        ├── 没有 @Test 注解？          → 跳过（DTO/工具类/package-info）
        ├── 含 @SpringBootTest 等注解？ → 集成测试（排除）
        ├── 继承名称含 Test/IT/Spring 的父类？ → 集成测试（排除）
        ├── 类名命中排除模式？          → 集成测试（排除）
        └── 其他含 @Test 的文件        → 单元测试 ✓（纳入运行）
```

管道使用**静态文本分析**（grep 源码），不是运行时反射。因此只要源码中出现匹配的字符串就算命中。

---

## 2. 管道如何判定单元测试 vs 集成测试

管道对测试的分类完全基于源码文本匹配，分类逻辑位于 `coverage_pipeline/test_ops.py` 的 `_classify_java_file()` 函数。

### 2.1 判定流程

| 步骤 | 检查内容 | 结果 |
|------|---------|------|
| 1 | 文件是否包含 `@Test` 注解？ | 否 → 跳过（不归类为测试） |
| 2 | 是否包含集成测试注解？（见 §4） | 是 → 集成测试（**排除**） |
| 3 | 是否继承名称含 `Test`/`IT`/`Spring` 的父类？ | 是 → 集成测试（**排除**） |
| 4 | 类名是否命中 Surefire 排除模式？（见 §3） | 是 → 集成测试（**排除**） |
| 5 | 以上都不满足 | → **单元测试（纳入运行）** |

### 2.2 关键区分

| | 单元测试（会被运行） | 集成测试（会被排除） |
|---|---|---|
| 注解 | `@Test`（JUnit 4/5） | `@SpringBootTest` 等 |
| Mock 方式 | `@Mock` + `@InjectMocks`（Mockito） | `@MockBean` + `@Autowired`（Spring） |
| Spring 上下文 | 不启动 | 启动完整或切片上下文 |
| 运行速度 | 毫秒级 | 秒~分钟级 |
| 覆盖率计入 | ✅ 是 | ❌ 否 |

---

## 3. 测试文件命名规范

### 3.1 必须遵守

- 测试文件必须以 `Test.java` 结尾：`OrderServiceTest.java` ✅
- 必须放在 `src/test/java/` 下，与被测类相同的包路径

### 3.2 以下命名模式会被自动排除

管道的 Surefire 命令会附加 `!pattern` 排除以下模式。**即使你的类不含 `@SpringBootTest`，只要命名命中就会被排除：**

| 排除模式 | 会被排除的示例 |
|---------|-------------|
| `*IT*` | `OrderServiceIT.java`、`MyITCase.java`、`PaymentIT.java` |
| `*ITCase*` | `OrderITCase.java` |
| `*SpringBoot*` | `AppSpringBootTest.java` |
| `*Testcontainer*` | `DbTestcontainerTest.java` |
| `*Integration*` | `OrderIntegrationTest.java` |
| `*RepositoryTest` | `OrderRepositoryTest.java` |
| `*JpaTest*` | `MyJpaTest.java` |
| `*WebMvcTest*` | `ControllerWebMvcTest.java` |
| `*MvcTest*` | `ApiMvcTest.java` |
| `*AcceptanceTest*` | `FeatureAcceptanceTest.java` |
| `*E2ETest*` | `FlowE2ETest.java` |

**命名对照：**

| 原来的命名（会被排除） | 改为（不会被排除） |
|--------------------|-----------------|
| `OrderServiceIT` | `OrderServiceTest` |
| `OrderIntegrationTest` | `OrderServiceTest` |
| `OrderRepositoryTest` | `OrderRepositoryUnitTest` 或直接把仓库层逻辑提取到 Service 层测试 |

---

## 4. 注解规则

### 4.1 可以使用的注解（不会被排除）

```java
// JUnit 5
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;

// Mockito
import org.mockito.Mock;
import org.mockito.InjectMocks;
import org.mockito.junit.jupiter.MockitoExtension;

// 使用方式
@ExtendWith(MockitoExtension.class)
class OrderServiceTest {
    @Mock
    private OrderRepository orderRepository;

    @InjectMocks
    private OrderService orderService;

    @Test
    void testCreateOrder() { ... }
}
```

### 4.2 会导致排除的注解（禁止在单元测试中使用）

以下 15 种注解只要在源码中出现就会被判定为集成测试：

| 注解 | 说明 |
|------|------|
| `@SpringBootTest` | 启动完整 Spring 上下文 |
| `@DataJpaTest` | JPA 切片测试 |
| `@DataMongoTest` | MongoDB 切片测试 |
| `@DataRedisTest` | Redis 切片测试 |
| `@WebMvcTest` | MVC 层切片测试 |
| `@WebFluxTest` | WebFlux 切片测试 |
| `@RestClientTest` | REST 客户端切片测试 |
| `@JsonTest` | JSON 序列化切片测试 |
| `@SpringJUnitConfig` | Spring JUnit 配置 |
| `@SpringJUnitWebConfig` | Spring JUnit Web 配置 |
| `@AutoConfigureMockMvc` | 自动配置 MockMvc |
| `@AutoConfigureWebTestClient` | 自动配置 WebTestClient |
| `@ContextConfiguration` | 手动指定上下文配置 |
| `@RunWith(SpringRunner.class)` | JUnit 4 Spring Runner |
| `@RunWith(SpringJUnit4ClassRunner.class)` | JUnit 4 Spring 类 Runner |

### 4.3 父类继承陷阱

即使你的子类不写上述注解，如果它**继承**的父类名称以 `Test` 或 `IT` 结尾，或者包含 `Spring`，也会被判定为集成测试：

```java
// 父类：名称以 "Test" 结尾 → 被判定为集成测试
public class BaseRestTest {
    @Autowired
    protected MockMvc mockMvc;
}

// 子类：虽然没有 @SpringBootTest，但因为继承 BaseRestTest 也会被排除！
public class OrderRestTest extends BaseRestTest {  // ← 排除！
    @Test
    public void testGetOrder() { ... }
}
```

**解决方案**：不要继承集成测试基类。用 Mockito 的 `@Mock` / `@InjectMocks` 替代。

---

## 5. 如何编写合格的单元测试

### 5.1 核心原则

1. **隔离测试**：每次只测一个类，Mock 所有依赖
2. **不启动 Spring 上下文**：不使用 `@SpringBootTest` 及任何切片注解
3. **使用 Mockito**：`@Mock` + `@InjectMocks` 替代 Spring 的 `@MockBean` + `@Autowired`
4. **测试业务逻辑**：而不是测试框架配置

### 5.2 完整示例：Service 层单元测试

**错误的写法（会被排除）：**

```java
package com.example.order.domain;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.mock.mockito.MockBean;

@SpringBootTest  // ← 导致被排除
class OrderDomainServiceTest {

    @Autowired
    private OrderDomainService orderDomainService;

    @MockBean
    private OrderRepository orderRepository;

    @MockBean
    private InventoryClient inventoryClient;

    @Test
    void testCreateOrder() {
        // 启动 Spring 上下文需要 10-30 秒
    }
}
```

**正确的写法（会被纳入）：**

```java
package com.example.order.domain;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import static org.mockito.Mockito.*;
import static org.junit.jupiter.api.Assertions.*;

@ExtendWith(MockitoExtension.class)  // ← 这条不会被排除
class OrderDomainServiceTest {

    @Mock
    private OrderRepository orderRepository;

    @Mock
    private InventoryClient inventoryClient;

    @InjectMocks
    private OrderDomainService orderDomainService;

    @Test
    void shouldCreateOrderWhenStockIsSufficient() {
        // Given
        CreateOrderCommand command = new CreateOrderCommand("SKU-001", 10);
        when(inventoryClient.checkStock("SKU-001")).thenReturn(100);
        when(orderRepository.save(any(Order.class))).thenAnswer(inv -> inv.getArgument(0));

        // When
        Order result = orderDomainService.createOrder(command);

        // Then
        assertNotNull(result);
        assertEquals("SKU-001", result.getSku());
        assertEquals(10, result.getQuantity());
        verify(inventoryClient).checkStock("SKU-001");
        verify(orderRepository).save(any(Order.class));
    }

    @Test
    void shouldThrowExceptionWhenStockIsInsufficient() {
        // Given
        CreateOrderCommand command = new CreateOrderCommand("SKU-001", 200);
        when(inventoryClient.checkStock("SKU-001")).thenReturn(50);

        // When & Then
        assertThrows(InsufficientStockException.class,
                () -> orderDomainService.createOrder(command));
        verify(orderRepository, never()).save(any());
    }
}
```

### 5.3 Controller 层单元测试

**错误的写法：**

```java
@WebMvcTest(OrderController.class)  // ← 导致被排除
class OrderControllerTest {
    @Autowired
    private MockMvc mockMvc;

    @MockBean
    private OrderApplicationService orderApplicationService;

    @Test
    void testGetOrder() throws Exception {
        mockMvc.perform(get("/api/orders/1"))
            .andExpect(status().isOk());
    }
}
```

**正确的写法：**

```java
@ExtendWith(MockitoExtension.class)
class OrderControllerTest {

    @Mock
    private OrderApplicationService orderApplicationService;

    @InjectMocks
    private OrderController orderController;

    @Test
    void shouldReturnOrderWhenExists() {
        when(orderApplicationService.getOrder(1L))
            .thenReturn(new OrderDTO(1L, "SKU-001"));

        ResponseEntity<OrderDTO> response = orderController.getOrder(1L);

        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertEquals("SKU-001", response.getBody().getSku());
    }
}
```

### 5.4 Repository 层测试

涉及数据库的测试（`@DataJpaTest`）天然是集成测试。如果你需要测试 Repository 的查询逻辑：

- **方式一（推荐）**：将复杂查询逻辑提取到 Domain Service，在 Service 层用 Mockito 测试
- **方式二**：如果必须测试数据库交互，将测试类命名为 `*IT.java`（如 `OrderRepositoryIT.java`），让它被明确排除，然后再为同模块的业务逻辑补写纯单元测试

### 5.5 项目中适合写单元测试的目标

| 层级 | 适合写单元测试的组件 | 测试方式 |
|------|-------------------|---------|
| Domain | Entity 方法、ValueObject、DomainService | Mock 外部依赖 |
| Application | ApplicationService、Assembler、Converter | Mock DomainService/Repository |
| Infrastructure | 纯逻辑的 Converter、Validator、工具类 | Mock 外部 API |
| API | Controller（不含 Spring MVC） | Mock ApplicationService |
| Common | 工具类、常量、枚举 | 直接调用 |

---

## 6. pom.xml 配置要求

### 6.1 不要硬编码 `<argLine>`

管道通过命令行 `-DargLine=-javaagent:jacocoagent.jar=...` 注入 JaCoCo Agent。如果 pom.xml 的 Surefire 插件配置中硬编码了 `<argLine>`，会**覆盖**管道的注入，导致 JaCoCo 无法记录覆盖率数据。

**错误的写法：**

```xml
<plugin>
    <groupId>org.apache.maven.plugins</groupId>
    <artifactId>maven-surefire-plugin</artifactId>
    <configuration>
        <argLine>-Xms512m -Xmx1024m</argLine>  <!-- 会覆盖掉 JaCoCo agent！ -->
    </configuration>
</plugin>
```

**正确的写法：**

```xml
<plugin>
    <groupId>org.apache.maven.plugins</groupId>
    <artifactId>maven-surefire-plugin</artifactId>
    <configuration>
        <!-- 使用 @{argLine} 保留 JaCoCo agent 注入，同时追加自己的 JVM 参数 -->
        <argLine>@{argLine} -Xms512m -Xmx1024m</argLine>
    </configuration>
</plugin>
```

> **说明**：`@{argLine}` 是 Maven Surefire 的延迟属性引用语法，可以在保留命令行传入的 `-DargLine` 的同时追加额外参数。

或者直接移除 `<argLine>` 配置，让管道完全控制。

### 6.2 不要硬编码 `<skipTests>true</skipTests>`

**错误的写法：**

```xml
<plugin>
    <groupId>org.apache.maven.plugins</groupId>
    <artifactId>maven-surefire-plugin</artifactId>
    <configuration>
        <skipTests>true</skipTests>  <!-- 硬编码导致 Surefire 不执行！ -->
    </configuration>
</plugin>
```

**正确的写法：**

```xml
<plugin>
    <groupId>org.apache.maven.plugins</groupId>
    <artifactId>maven-surefire-plugin</artifactId>
    <configuration>
        <skipTests>${skipTests}</skipTests>  <!-- 属性引用，尊重命令行覆盖 -->
    </configuration>
</plugin>
```

### 6.3 确保标准目录布局

```
<module>/
  pom.xml
  src/
    main/java/     ← 必须有，JaCoCo XML 生成时需要 classfiles
    test/java/     ← 必须有，管道扫描测试类的入口
```

---

## 7. 目录结构

测试类必须遵循 Maven 标准布局，与被测类**包路径一致**：

```
domain/your-domain-module/
  pom.xml
  src/
    main/java/com/example/wms/order/domain/
      OrderDomainService.java
      Order.java
    test/java/com/example/wms/order/domain/
      OrderDomainServiceTest.java     ← 同一包路径
      OrderTest.java
```

管道扫描 `src/test/java/` 下的所有 `.java` 文件，自动推导全限定类名。

---

## 8. 常见问题排查

### 8.1 覆盖率为 0% 的诊断步骤

按优先级从高到低逐项排查：

| # | 检查项 | 如何确认 | 修复 |
|---|-------|---------|------|
| 1 | `src/test/java/` 目录是否存在？ | `ls src/test/java/` | 创建目录，添加测试类 |
| 2 | pom.xml 是否硬编码 `<skipTests>true</skipTests>`？ | `grep "skipTests" pom.xml` | 改为 `<skipTests>${skipTests}</skipTests>` |
| 3 | 测试类名是否命中排除模式？ | 检查类名是否含 `IT`/`Integration`/`SpringBoot` 等 | 改名为 `*Test.java` |
| 4 | 测试类是否使用了 `@SpringBootTest` 等排除注解？ | 搜索 `@SpringBootTest` 等 | 改用 Mockito `@Mock` + `@InjectMocks` |
| 5 | 是否继承了名称含 `Test`/`IT`/`Spring` 的父类？ | 检查 `extends` 语句 | 移除继承，使用组合 |
| 6 | pom.xml 是否硬编码了 `<argLine>`？ | 检查 Surefire 插件配置 | 加 `@{argLine}` 或移除 |
| 7 | `target/jacoco.exec` 是否产出？ | `ls target/jacoco.exec` | 如果没产出说明测试根本没跑 |

### 8.2 管道诊断码速查

审计报告中每个模块会显示诊断码，含义如下：

| 诊断码 | 含义 | 根因 |
|-------|------|------|
| `[XML✓]` | 正常，有覆盖率数据 | — |
| `[无src/test]` | 该模块没有 `src/test/java/` 目录 | 尚未编写测试 |
| `[pom-skipTests]` | pom.xml 硬编码 `<skipTests>true</skipTests>` | Surefire 被跳过 |
| `[Surefire-exclude]` | 测试类名命中排除模式（如 `*IT*`） | 改名 |
| `[Surefire-0测试]` | 有测试目录但未产出 `jacoco.exec` | 测试未执行或全部被过滤 |
| `[无XML]` | 其他原因，兜底诊断 | 需进一步排查 |

### 8.3 jacoco.exec 产出但覆盖率仍为 0%

- 你的测试跑了但**没有覆盖到变更的代码行**（测试调用的方法不是 git diff 中变更的那些）
- 测试只覆盖了未变更的旧代码，变更的代码路径没有被测试执行到

### 8.4 Surefire 输出 "Tests are skipped"

- 该模块下所有测试类都被判定为集成测试（全被排除了）
- 测试类不含 `@Test` 注解（管道直接过滤掉了，不会出现在 `-Dtest=` 列表中）
- `<skipTests>true</skipTests>` 硬编码

---

## 9. 代码对照：Before / After

### 示例 1：Domain Service

**Before（会被排除）：**

```java
@SpringBootTest
class PickTaskDomainServiceTest {
    @Autowired
    private PickTaskDomainService service;
    @MockBean
    private PickTaskRepository repository;

    @Test
    void testAllocatePickTask() { ... }
}
```

**After（会被纳入）：**

```java
@ExtendWith(MockitoExtension.class)
class PickTaskDomainServiceTest {
    @Mock
    private PickTaskRepository repository;
    @InjectMocks
    private PickTaskDomainService service;

    @Test
    void shouldAllocatePickTaskWhenCapacityAvailable() { ... }
}
```

### 示例 2：Application Service

**Before（会被排除）：**

```java
@SpringBootTest
class OutOrderApplicationServiceTest {
    @Autowired
    private OutOrderApplicationService service;
    @MockBean
    private OutOrderDomainService domainService;
}
```

**After（会被纳入）：**

```java
@ExtendWith(MockitoExtension.class)
class OutOrderApplicationServiceTest {
    @Mock
    private OutOrderDomainService domainService;
    @Mock
    private OutOrderRepository repository;
    @InjectMocks
    private OutOrderApplicationService service;
}
```

### 示例 3：Repository（含数据库操作）

**Before（会被排除，因为 `@DataJpaTest`）：**

```java
@DataJpaTest
class OutOrderRepositoryTest {
    @Autowired
    private TestEntityManager em;
    @Autowired
    private OutOrderRepository repository;

    @Test
    void testFindByOrderNo() { ... }
}
```

**After（两种方案）：**

方案 A：把复杂查询逻辑提取到 Domain Service，用 Mockito 测试：

```java
@ExtendWith(MockitoExtension.class)
class OutOrderDomainServiceTest {
    @Mock
    private OutOrderRepository repository;
    @InjectMocks
    private OutOrderDomainService domainService;

    @Test
    void shouldFindOrderByOrderNo() {
        when(repository.findByOrderNo("ORD-001")).thenReturn(Optional.of(mockOrder));
        Order result = domainService.getOrder("ORD-001");
        assertNotNull(result);
    }
}
```

方案 B：如需保留数据库集成测试，将文件命名为 `OutOrderRepositoryIT.java`（明确定位为集成测试，被管道排除）。

---

## 附录 A：快速自查清单

编写新的单元测试时，逐项确认：

- [ ] 测试文件位于 `src/test/java/` 下，包路径与源码一致
- [ ] 文件名以 `Test.java` 结尾，不含 `IT`/`Integration`/`SpringBoot` 等排除关键词
- [ ] 使用 JUnit 5 `@Test` 注解（`org.junit.jupiter.api.Test`）
- [ ] 使用 `@ExtendWith(MockitoExtension.class)` 管理 Mock 生命周期
- [ ] 使用 `@Mock` + `@InjectMocks` 替代 `@MockBean` + `@Autowired`
- [ ] 不含 `@SpringBootTest` / `@DataJpaTest` / `@WebMvcTest` 等 Spring 注解
- [ ] 不继承任何名称含 `Test`/`IT`/`Spring` 的父类
- [ ] pom.xml 中 Surefire 的 `<argLine>` 包含 `@{argLine}` 或不配置
- [ ] pom.xml 中 Surefire 的 `<skipTests>` 不硬编码为 `true`
- [ ] 被测类在 `src/main/java/` 下有对应的源码

---

## 附录 B：管道错误诊断码速查

| 诊断码 | 含义 | 原因 |
|-------|------|------|
| `[XML✓]` | 正常 | 该模块有 JaCoCo XML，有覆盖率数据 |
| `[无src/test]` | 无测试目录 | `src/test/java/` 不存在 |
| `[pom-skipTests]` | POM 跳过测试 | pom.xml 中硬编码 `<skipTests>true</skipTests>` |
| `[Surefire-exclude]` | 类名被排除 | 测试类名匹配 `*IT*`/`*Integration*` 等排除模式 |
| `[Surefire-0测试]` | 未产出 exec | `src/test/` 存在但 `target/jacoco.exec` 未生成 |
| `[无XML]` | 其他原因 | 兜底诊断，需进一步排查 |
