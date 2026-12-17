---
name: write-unit-test
description: 编写 Java 单元测试 —— 生成能被 JaCoCo/diff-cover 覆盖率管道采集的单元测试。当用户在 Java 项目中提到写单测、单元测试、写测试、test、覆盖率、单测覆盖率、帮我写测试、这个类怎么测、补测试、补充单测时触发。也适用于用户打开一个 Java 源码文件后让你"给它写个测试"或"补充测试覆盖率"的场景。只要是 Java 项目中的测试编写任务就应触发。
disable-model-invocation: true
---

# Java 单元测试编写（覆盖率管道兼容）

编写 Mockito/JUnit 测试本身的写法交给你自己判断（读源码、设计用例、写 Mock/断言，你已经很擅长这些）。本文档只写你自己想不到的东西：**强制的验证纪律**、**这个项目管道特有的、纯靠字符串匹配的判定规则**，以及**写测试前必须先探测的项目实际约定**。

## 完成的定义（硬性要求，不允许跳过）

**写完测试文件 ≠ 完成任务。** 编译和运行必须用 Bash 工具真实执行过，才能对用户说"完成"。

1. 写完/改完测试文件后，下一步必须是用 Bash 执行编译，不是回复用户：
   ```bash
   cd <project-root> && mvn test-compile -pl <module-path> -am 2>&1 | tail -80
   ```
   编译失败就照着错误信息修，重新编译，**循环到 `BUILD SUCCESS` 为止，没有次数上限**，不能因为改了几次没过就放弃并汇报完成。
2. 编译通过后，用 Bash 执行测试：
   ```bash
   cd <project-root> && mvn test -pl <module-path> -Dtest=<TestClassName> 2>&1 | tail -80
   ```
   失败就修，循环到 `Tests run: N, Failures: 0, Errors: 0` 为止。
3. 回复用户时，必须附带你**刚刚实际执行**的命令和**真实终端输出片段**（`BUILD SUCCESS` / `Tests run...`）。没有这段真实输出，就不能用"完成"、"已通过"、"没问题"之类的措辞，必须如实说"未验证"。
4. 如果 Bash 不可用，或 mvn 因权限/网络/依赖下载超时跑不起来：立即停止，明确告知用户"环境无法执行编译/运行验证"，不要假装通过。
5. 模块大、编译慢时用 `-pl <module> -am` 限定范围，别因为"跑起来太慢"就跳过验证。

## 覆盖范围：只覆盖近 7 天的增量代码

单测只针对近 7 天内新增/修改的代码编写，不强制补历史遗留代码。写测试前先用 `git diff --since="7 days ago" --name-only` 或 `git log --since="7 days ago" --name-only` 定位近 7 天的改动文件，只给这些文件（及其新增/改动的方法）写测试；近 7 天内未改动的类和方法不在本次覆盖范围内。

## 管道如何判定一个测试能被采集（纯字符串匹配，非运行时反射）

覆盖率管道只运行"单元测试"来收集 JaCoCo 数据，判定方式是**对源码文本做静态匹配**，不是真的分析语义。测试文件要被纳入运行，必须同时满足：

1. 文件位于 `src/test/java/` 下，文件名以 `Test.java` 结尾
2. 文件名**不含**排除模式：`*IT*`、`*ITCase*`、`*SpringBoot*`、`*Testcontainer*`、`*Integration*`、`*RepositoryTest`、`*JpaTest*`、`*WebMvcTest*`、`*MvcTest*`、`*AcceptanceTest*`、`*E2ETest*`
3. 源码中**不包含**以下任意字符串（哪怕是注释里出现也会被误判命中）：`@SpringBootTest`、`@DataJpaTest`、`@DataMongoTest`、`@DataRedisTest`、`@WebMvcTest`、`@WebFluxTest`、`@RestClientTest`、`@JsonTest`、`@SpringJUnitConfig`、`@SpringJUnitWebConfig`、`@AutoConfigureMockMvc`、`@AutoConfigureWebTestClient`、`@ContextConfiguration`、`@RunWith(SpringRunner`、`@RunWith(SpringJUnit4ClassRunner`
4. 不继承名称以 `Test`/`IT` 结尾、或含 `Spring` 的父类（管道用正则 `extends\s+(\w+)` 匹配）
5. 源码中含 `@Test` 注解

用 `@Mock` + `@InjectMocks`（或构造器传 Mock），不要用 `@MockBean` + `@Autowired`，不要用任何 Spring 测试注解或切片测试（`@WebMvcTest`/`@DataJpaTest` 等）——这些会被规则 3 直接排除，无论测试逻辑本身写得多好。

## 写测试前先探测项目已有规范（禁止直接套通用模板）

不同项目的测试框架版本、约定、基础设施差异很大，凭通用知识写出来的测试很可能在这个具体项目里编译不过或风格不符。写第一行测试代码之前，先做：

1. **找同模块/同包下已有的 `*Test.java` 作为样本**：看它用的是 JUnit 4（`@RunWith`）还是 JUnit 5（`@ExtendWith`）、断言库是 JUnit `Assertions` 还是 AssertJ/Hamcrest、Mock 注入方式是构造器还是字段——跟已有测试保持一致，不要自己另起一套。
2. **检查 pom.xml 里 `mockito-core`/`junit` 的版本**：确认 `MockedStatic`（需 Mockito 3.4+ 或 `mockito-inline`）、JUnit5 扩展模型是否真的可用，不要假设都支持。
3. **检查项目是否已有公共测试基类/工具类**（如 `BaseUnitTest`、测试数据构建的 `TestDataFactory`/`TestFixtures`）：如果有，复用它，不要重复造轮子或引入不一致的写法。
4. 如果同模块没有已有测试可参考，再退回到通用 JUnit5 + Mockito 写法。
5. **混合项目用JUnit5 + Mockito 写法**：既有JUnit4也有JUnit5的，直接用JUnit5 + Mockito 写法。

## 只读被测类本身不够：跨类依赖链路 + 分层边界

只读被测类的方法签名去写 Mock，很容易 mock 出跟依赖类真实行为不符的假设，或者把测试的职责范围搞错层级。分析被测类、决定要 mock 什么、断言什么之前，额外做两件事：

1. **跳进关键依赖类看一眼真实实现，而不是只凭方法名猜行为**：尤其是那些被测方法里调用后会决定分支走向的依赖（比如 `xxxRepository.findById` 返回值的哪个字段驱动了 if 分支，`xxxApi.check` 抛什么异常、什么条件抛）。如果只凭接口签名和方法名猜测返回结构，mock 出来的数据形状很容易和被测逻辑实际读取的字段不一致，导致断言/分支覆盖不到点上。
2. **确认被测类在分层架构中的职责边界，测试范围不要越界**：比如 DDD 项目里，Domain 层的类不应该在测试里断言 Application 层的编排逻辑；反过来，测 Application/编排层时，不要把它依赖的 Domain 内部私有规则也断言一遍——那是 Domain 层自己的测试该覆盖的。分不清边界时，看这个类实际调用的下一层依赖是被 mock 掉的，只测"这一层自己新增的逻辑"，不要为了凑覆盖率把下一层的行为也断言进来（那样一旦下层改动，这层的测试会跟着无关地挂掉）。

## pom.xml 隐藏坑（会让测试跑了但覆盖率仍是 0%，且没有任何报错提示）

如果用户反馈测试写好了、也跑通了，但管道显示覆盖率 0%，检查目标模块 `pom.xml` 的 Surefire 配置：

- `<argLine>` 不能硬编码覆盖，必须保留 `@{argLine}` 前缀（否则会覆盖管道注入的 JaCoCo agent）
- `<skipTests>` 不能硬编码为 `true`，必须用 `${skipTests}` 属性引用

详细排查步骤见 `references/test_unit_standard.md` §8。

## 静态方法依赖：反射初始化 + 真实调用（MockedStatic 用不了时）

被测类调用了某个工具类的**静态方法**（如 `SomeSignUtils.sign()`、`DateUtil.format()`），而项目的 Mockito 版本是 3.1.0/3.2.x，**不支持 `MockedStatic`**（3.4+ 才有，或需引入 `mockito-inline`）。别死磕 `mockStatic`，也别用 `PowerMock` 引入新依赖。用反射初始化静态字段 + 真实调用的迂回方案：

```java
@BeforeEach
void setUp() throws Exception {
    // 被测类依赖的静态字段通常是 @Value 注入，测试环境没 Spring 容器，必须兜底
    setStaticField(SomeSignUtils.class, "appKey", "YOUR_APP_KEY");
    setStaticField(SomeSignUtils.class, "secret", "YOUR_APP_SECRET");
}

private static void setStaticField(Class<?> clazz, String fieldName, Object value) throws Exception {
    Field field = clazz.getDeclaredField(fieldName);
    field.setAccessible(true);
    field.set(null, value);
}
```

适用前提：被测类**不依赖**该静态方法的特定返回值分支（比如仅用它签名计算后填到请求里），只关心"被调用且不抛异常"。如果静态方法本身有复杂分支，优先考虑在测试基类里给静态字段一个合理的默认值。

## 第三方静态工具转换的数据形态：必须模拟"feign 反序列化后"的真实结构

很多 `feign` 返回的 `JsonResponse<JSONObject>`，被测类用 `data.get("xxx")` 取出来后传给 `MapToBeanUtil.convertListObjectToListBean(obj, Bean.class)` 这类工具。如果在 mock 时直接把 `List<Bean>` 塞进 `data`（或用 `data.put("xxx", listOfBeans)`），**`MapToBeanUtil` 转换后会得到空列表**，被测类走到 "配置为空 / 查不到" 分支直接 return，表现为 `Wanted but not invoked: bopFeign.xxx()`。

正确做法：先用 `JSON.toJSON(bean)` 把 bean 序列化成 `JSONObject`，再装进 `JSONArray`，塞进 mock 返回的 `JSONObject`：

```java
private JsonResponse<JSONObject> stubOwnerConfigResponse(List<WhOwnerConfig> configs) {
    JSONArray jsonArray = new JSONArray();
    for (WhOwnerConfig c : configs) {
        jsonArray.add(JSON.toJSON(c));   // ← 关键：转成 JSONObject 模拟反序列化后的形态
    }
    JSONObject json = new JSONObject();
    json.put("WhOwnerConfig", jsonArray);

    JsonResponse<JSONObject> response = new JsonResponse<>();
    response.setCode("0");
    response.setMsg("success");
    response.setData(json);
    return response;
}
```

**诊断信号**：用例失败但控制台日志里有 `查询出来的XXX为空` 字样，几乎都是这个原因。

**调试技巧**：写一个临时 `XxxDebugTest`，在 try/catch 里调用被测方法 + `System.out.println("DEBUG: ...")`，跑一次能看清实际走到了哪个分支、是不是 `MapToBeanUtil` 转出来空。

## Mockito strict stubbing：多分支用例必须用 LENIENT

Mockito 5+ / `MockitoExtension` 默认是 `STRICT_STUBS`，对每个 `when(...).thenReturn(...)` 都校验"必须被实际调用"，否则抛 `UnnecessaryStubbingException`。但在写多分支测试时，同一个 mock 的某个 stub 可能在某些用例里不被调用（因为走的是另一条分支），会无差别报错。

解决方法（**首选**）：

```java
@ExtendWith(MockitoExtension.class)
@MockitoSettings(strictness = Strictness.LENIENT)
class XxxTest { ... }
```

适用范围：被测类有多条 if/else 分支，公共 stub 在某些分支下走不到的测试类。

不要图省事全部加 `lenient()`，那会掩盖真正"stub 写错"的问题。

## feign/Repository mock 返回 `JsonResponse` 的 code 字段

被测类经常用项目里某个 `CommonUtil.success(jsonResponse)` / `ResponseUtils.isSuccess(resp)` 之类的工具判断响应是否成功，**该工具判断的 code 值不一定是 `"200"` 或 `"0"`**。写测试前必须看真实代码：

```java
// 例：CommonUtil.success
public static <T> boolean success(JsonResponse<T> jsonResponse) {
    return (null != jsonResponse && FutureCommonConstants.SUCCESS.getCode().equals(jsonResponse.getCode()));
}
```

去 `FutureCommonConstants`（或同名的常量类）查 `SUCCESS` 枚举的 `getCode()` 是什么值，再 setCode。

否则会出现：mock 返回值看起来"长得对"，但被测类一调就抛 `BusinessException` / 直接走到错误分支，最后 `Wanted but not invoked`。

## 构建命令陷阱：`mvn test` 单跑模块 vs `-am` 带依赖

**问题**：`mvn test -pl <module>` 单独跑某个模块的测试时，明明 jar 在本地 m2 仓库里，编译时却报"找不到类 X"（X 是项目内其他模块的类，存在于 `common/target/classes` 和 `common-1.0.1.jar`）。

**原因**：Maven 3.x 默认 `<updatePolicy>always</updatePolicy>`，每次跑 test 都会尝试去远程仓库解析所有依赖的 metadata。网络抽风时部分依赖解析失败，导致 classpath 残缺。

**解决方案**：
1. **优先用 `-am`（also-make）**：把直接依赖的兄弟模块也带进 reactor：
   ```bash
   mvn test -o -pl common,domain/your-domain-module -am
   ```
   这种方式会让依赖模块在本次构建中重新编译并被 reactor 引用，避开 m2 仓库 metadata 问题。

2. **`-o`（offline）必须加**：避免 metadata 远程下载。

3. **`Tests run: 0` 异常**：如果你看到 `Tests run: 0, Failures: 0, Errors: 0`，说明 surefire 没找到测试类。先检查类是否真的被编译（`target/test-classes/...` 下有没有 class 文件），再用 `mvn test` 而非 `mvn surefire:test`（后者不走 provider 协商）。

## 不适合写纯单元测试的场景

遇到以下类型，直接告知用户，别硬写：纯 Spring Data JPA Repository 接口（改名 `*IT.java` 走集成测试）、Spring `@Configuration` 类、纯 DTO/POJO、只做参数绑定转发的 Controller（测它委托的 Service 即可）。

# Rules
1. **仅支持java项目编写单测** - 如果当前项目不是 java项目，直接提醒用户：‘当前仅支持 java项目的单测编写‘
2. **review** - review 一遍写的单测，确保覆盖率管道能采集到，且符合项目约定
