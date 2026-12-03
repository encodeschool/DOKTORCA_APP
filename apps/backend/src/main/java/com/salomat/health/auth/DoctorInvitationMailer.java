package com.salomat.health.auth;

import com.salomat.health.common.BusinessException;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.mail.MailException;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.stereotype.Component;

@Component
public class DoctorInvitationMailer {
    private static final Logger log = LoggerFactory.getLogger(DoctorInvitationMailer.class);
    private final ObjectProvider<JavaMailSender> mailSenders;
    private final String smtpHost;
    private final String from;

    public DoctorInvitationMailer(ObjectProvider<JavaMailSender> mailSenders,
                                  @Value("${spring.mail.host:}") String smtpHost,
                                  @Value("${app.mail.from:}") String from) {
        this.mailSenders = mailSenders;
        this.smtpHost = smtpHost;
        this.from = from;
    }

    public void sendSetupLink(String email, String doctorName, String setupUrl) {
        JavaMailSender mailSender = configuredSender();
        SimpleMailMessage message = new SimpleMailMessage();
        message.setFrom(from);
        message.setTo(email);
        message.setSubject("Set up your Salomat doctor account");
        message.setText("Hello " + doctorName + ",\n\n"
                + "Your doctor profile has been created. Use this one-time link within 48 hours "
                + "to set your password and access the doctor panel:\n\n"
                + setupUrl + "\n\n"
                + "If you did not expect this invitation, you can ignore this email.");
        try {
            mailSender.send(message);
        } catch (MailException e) {
            log.warn("Doctor invitation email delivery failed: {}", e.getClass().getSimpleName());
            throw new BusinessException(HttpStatus.SERVICE_UNAVAILABLE,
                    "EMAIL_DELIVERY_FAILED", "Could not send the doctor invitation email");
        }
    }

    public void ensureConfigured() {
        configuredSender();
    }

    private JavaMailSender configuredSender() {
        JavaMailSender sender = mailSenders.getIfAvailable();
        if (smtpHost.isBlank() || from.isBlank() || sender == null) {
            throw new BusinessException(HttpStatus.SERVICE_UNAVAILABLE,
                    "EMAIL_NOT_CONFIGURED", "Email invitations are not configured on this server");
        }
        return sender;
    }
}
