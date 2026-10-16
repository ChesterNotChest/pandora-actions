package com.pandora.server;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.context.annotation.Bean;

import java.time.Clock;
import java.time.ZoneId;

@SpringBootApplication
public class PandoraServerApplication {

	public static void main(String[] args) {
		SpringApplication.run(PandoraServerApplication.class, args);
	}

	/**
	 * 服务端时钟，固定东八区。
	 *
	 * <p>注入 {@link Clock} 而不是在各处直接调 {@code LocalDateTime.now()}：实体的
	 * 「创建时间」是不可变生命周期元数据，完成率又按东八区自然月归属，
	 * 两处都要求时间点唯一且可在测试中固定。
	 *
	 * <p>时区写在这里而不是散在调用点，是因为「自然月」是东八区的自然月 ——
	 * 换一个时区，同一个月的边界就变了，完成率随之不同。
	 */
	@Bean
	public Clock pandoraClock() {
		return Clock.system(ZoneId.of("Asia/Shanghai"));
	}

}
