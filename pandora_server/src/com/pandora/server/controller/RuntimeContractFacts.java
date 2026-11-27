package com.pandora.server.controller;

import com.pandora.server.services.shared.TargetSchemaContractValidator.ContractFacts;
import com.pandora.server.services.shared.TargetSchemaContractValidator.Route;
import org.springframework.beans.BeansException;
import org.springframework.context.ApplicationContext;
import org.springframework.stereotype.Component;
import org.springframework.web.bind.annotation.RequestMethod;
import org.springframework.web.servlet.mvc.method.RequestMappingInfo;
import org.springframework.web.servlet.mvc.method.annotation.RequestMappingHandlerMapping;
import java.util.*;

@Component
public class RuntimeContractFacts implements ContractFacts {

    private final ApplicationContext applicationContext;

    public RuntimeContractFacts(ApplicationContext applicationContext) {
        this.applicationContext = Objects.requireNonNull(applicationContext);
    }

    @Override
    public Set<String> beanNames() {
        return Set.of(applicationContext.getBeanDefinitionNames());
    }

    @Override
    public Set<String> beanTypeNames() {
        Set<String> types = new LinkedHashSet<>();
        for (String beanName : applicationContext.getBeanDefinitionNames()) {
            try {
                Class<?> type = applicationContext.getType(beanName);
                if (type != null) {
                    types.add(type.getName());
                }
            } catch (BeansException ignored) {
                // 取不到类型的 bean 仍有 bean 名可判定；不让单个 FactoryBean 阻断启动检查。
            }
        }
        return Set.copyOf(types);
    }

    @Override
    public Set<Route> routes() {
        RequestMappingHandlerMapping mapping;
        try {
            mapping = applicationContext.getBean(
                    "requestMappingHandlerMapping", RequestMappingHandlerMapping.class);
        } catch (BeansException failure) {
            throw new IllegalStateException(
                    "缺少 requestMappingHandlerMapping，无法确认旧路由未注册", failure);
        }
        Set<Route> routes = new LinkedHashSet<>();
        for (Map.Entry<RequestMappingInfo, ?> entry : mapping.getHandlerMethods().entrySet()) {
            RequestMappingInfo info = entry.getKey();
            Set<String> methods = new LinkedHashSet<>();
            for (RequestMethod method : info.getMethodsCondition().getMethods()) {
                methods.add(method.name());
            }
            for (String pattern : info.getPatternValues()) {
                routes.add(new Route(pattern, methods));
            }
        }
        return Set.copyOf(routes);
    }
}
