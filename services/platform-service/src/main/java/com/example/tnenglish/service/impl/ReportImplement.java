package com.example.tnenglish.service.impl;

import com.example.tnenglish.dto.response.PremiumRevenueReportItemDTO;
import com.example.tnenglish.dto.response.InternalUserSummaryView;
import com.example.tnenglish.entity.PremiumPayment;
import com.example.tnenglish.enums.ErrorCode;
import com.example.tnenglish.enums.PremiumPaymentStatus;
import com.example.tnenglish.enums.ReportFormat;
import com.example.tnenglish.exception.AppException;
import com.example.tnenglish.repository.PremiumPaymentRepository;
import com.example.tnenglish.service.interfaces.ReportService;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import lombok.extern.slf4j.Slf4j;
import net.sf.jasperreports.engine.JRException;
import net.sf.jasperreports.engine.JasperCompileManager;
import net.sf.jasperreports.engine.JasperExportManager;
import net.sf.jasperreports.engine.JasperFillManager;
import net.sf.jasperreports.engine.JasperPrint;
import net.sf.jasperreports.engine.JasperReport;
import net.sf.jasperreports.engine.data.JRBeanCollectionDataSource;
import net.sf.jasperreports.engine.export.JRCsvExporter;
import net.sf.jasperreports.engine.export.ooxml.JRXlsxExporter;
import net.sf.jasperreports.export.SimpleExporterInput;
import net.sf.jasperreports.export.SimpleOutputStreamExporterOutput;
import net.sf.jasperreports.export.SimpleWriterExporterOutput;
import net.sf.jasperreports.export.SimpleXlsxReportConfiguration;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.text.NumberFormat;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

@Slf4j
@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
public class ReportImplement implements ReportService {

    private static final ZoneId VN_ZONE = ZoneId.of("Asia/Saigon");
    private static final DateTimeFormatter VN_DATETIME =
            DateTimeFormatter.ofPattern("dd/MM/yyyy HH:mm").withZone(VN_ZONE);
    private static final NumberFormat VND_FORMAT = NumberFormat.getInstance(Locale.of("vi", "VN"));

    private static final ConcurrentHashMap<String, JasperReport> REPORT_CACHE = new ConcurrentHashMap<>();

    PremiumPaymentRepository premiumPaymentRepository;
    com.example.tnenglish.client.AuthApiClient authApiClient;

    @Override
    @Transactional(readOnly = true)
    public byte[] generatePremiumRevenueReport(int month, int year, ReportFormat format) {
        Instant from = LocalDate.of(year, month, 1)
                .atStartOfDay(VN_ZONE).toInstant();
        Instant to = LocalDate.of(year, month, 1)
                .plusMonths(1).atStartOfDay(VN_ZONE).toInstant();

        List<PremiumPayment> payments = premiumPaymentRepository.findAllPaymentsInRange(from, to);

        var users=payments.stream().map(PremiumPayment::getUserId).distinct().toList();
        Map<String,InternalUserSummaryView> payers=new HashMap<>();
        for(int fromIndex=0;fromIndex<users.size();fromIndex+=500)
            authApiClient.getBatch(users.subList(fromIndex,Math.min(fromIndex+500,users.size()))).forEach(u->payers.put(u.id(),u));
        List<PremiumRevenueReportItemDTO> reportItems = payments.stream()
                .map(p->mapToReportItem(p,payers.get(p.getUserId())))
                .toList();

        long totalRevenue = payments.stream()
                .filter(p -> p.getStatus() == PremiumPaymentStatus.PAID)
                .mapToLong(PremiumPayment::getAmountVnd)
                .sum();
        int countPaid = (int) payments.stream()
                .filter(p -> p.getStatus() == PremiumPaymentStatus.PAID).count();
        int countPending = (int) payments.stream()
                .filter(p -> p.getStatus() == PremiumPaymentStatus.PENDING).count();
        int countFailed = (int) payments.stream()
                .filter(p -> p.getStatus() == PremiumPaymentStatus.FAILED).count();

        Map<String, Object> parameters = new HashMap<>();
        parameters.put("REPORT_MONTH", month);
        parameters.put("REPORT_YEAR", year);
        parameters.put("GENERATED_AT", VN_DATETIME.format(Instant.now()));
        parameters.put("TOTAL_REVENUE_VND", totalRevenue);
        parameters.put("TOTAL_REVENUE_FORMATTED", VND_FORMAT.format(totalRevenue));
        parameters.put("COUNT_PAID", countPaid);
        parameters.put("COUNT_PENDING", countPending);
        parameters.put("COUNT_FAILED", countFailed);
        parameters.put("COUNT_TOTAL", payments.size());

        JRBeanCollectionDataSource dataSource = new JRBeanCollectionDataSource(reportItems);
        return fillAndExport("/reports/premium-revenue-report.jrxml", parameters, dataSource, format);
    }


    private PremiumRevenueReportItemDTO mapToReportItem(PremiumPayment p,InternalUserSummaryView payer) {
        return PremiumRevenueReportItemDTO.builder()
                .userName(payer == null ? p.getUserId() : payer.userName())
                .userEmail(payer == null ? "" : payer.email())
                .packageType(p.getPackageType().name())
                .packageLabel(mapPackageLabel(p.getPackageType().name()))
                .amountVnd(p.getAmountVnd())
                .status(p.getStatus().name())
                .statusLabel(mapStatusLabel(p.getStatus().name()))
                .txnRef(truncate(p.getTxnRef(), 16))
                .paidAt(p.getPaidAt() != null ? VN_DATETIME.format(p.getPaidAt())
                        : VN_DATETIME.format(p.getCreatedAt()))
                .build();
    }

    private String mapPackageLabel(String packageType) {
        return switch (packageType) {
            case "ONE_MONTH" -> "1 Tháng";
            case "THREE_MONTHS" -> "3 Tháng";
            case "ONE_YEAR" -> "1 Năm";
            default -> packageType;
        };
    }

    private String mapStatusLabel(String status) {
        return switch (status) {
            case "PAID" -> "Thành công";
            case "PENDING" -> "Đang chờ";
            case "FAILED" -> "Thất bại";
            default -> status;
        };
    }

    private String truncate(String s, int maxLen) {
        if (s == null) return null;
        return s.length() <= maxLen ? s : s.substring(0, maxLen) + "...";
    }

    private byte[] fillAndExport(
            String jrxmlPath,
            Map<String, Object> parameters,
            JRBeanCollectionDataSource dataSource,
            ReportFormat format
    ) {
        try {
            JasperReport jasperReport = REPORT_CACHE.computeIfAbsent(jrxmlPath, path -> {
                try {
                    InputStream is = getClass().getResourceAsStream(path);
                    if (is == null) {
                        throw new RuntimeException("Report template not found: " + path);
                    }
                    return JasperCompileManager.compileReport(is);
                } catch (JRException e) {
                    throw new RuntimeException("Failed to compile report: " + path, e);
                }
            });

            JasperPrint jasperPrint = JasperFillManager.fillReport(jasperReport, parameters, dataSource);

            return switch (format) {
                case PDF -> exportToPdf(jasperPrint);
                case XLSX -> exportToXlsx(jasperPrint);
                case CSV -> exportToCsv(jasperPrint);
            };
        } catch (JRException e) {
            log.error("Report generation failed for template: {}", jrxmlPath, e);
            throw new AppException(ErrorCode.REPORT_GENERATION_FAILED);
        }
    }

    private byte[] exportToPdf(JasperPrint jasperPrint) throws JRException {
        return JasperExportManager.exportReportToPdf(jasperPrint);
    }

    private byte[] exportToXlsx(JasperPrint jasperPrint) throws JRException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        JRXlsxExporter exporter = new JRXlsxExporter();
        exporter.setExporterInput(new SimpleExporterInput(jasperPrint));
        exporter.setExporterOutput(new SimpleOutputStreamExporterOutput(out));

        SimpleXlsxReportConfiguration config = new SimpleXlsxReportConfiguration();
        config.setOnePagePerSheet(false);
        config.setDetectCellType(true);
        config.setRemoveEmptySpaceBetweenRows(true);
        config.setWhitePageBackground(false);
        exporter.setConfiguration(config);

        exporter.exportReport();
        return out.toByteArray();
    }

    private byte[] exportToCsv(JasperPrint jasperPrint) throws JRException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        JRCsvExporter exporter = new JRCsvExporter();
        exporter.setExporterInput(new SimpleExporterInput(jasperPrint));
        exporter.setExporterOutput(new SimpleWriterExporterOutput(out, "UTF-8"));
        exporter.exportReport();
        return out.toByteArray();
    }
}
