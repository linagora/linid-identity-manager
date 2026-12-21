/*
 * Copyright (C) 2020-2026 Linagora
 *
 * This program is free software: you can redistribute it and/or modify it under the terms of the GNU Affero General
 * Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option)
 * any later version, provided you comply with the Additional Terms applicable for LinID Identity Manager software by
 * LINAGORA pursuant to Section 7 of the GNU Affero General Public License, subsections (b), (c), and (e), pursuant to
 * which these Appropriate Legal Notices must notably (i) retain the display of the "LinID™" trademark/logo at the top
 * of the interface window, the display of the “You are using the Open Source and free version of LinID™, powered by
 * Linagora © 2009–2013. Contribute to LinID R&D by subscribing to an Enterprise offer!” infobox and in the e-mails
 * sent with the Program, notice appended to any type of outbound messages (e.g. e-mail and meeting requests) as well
 * as in the LinID Identity Manager user interface, (ii) retain all hypertext links between LinID Identity Manager
 * and https://linid.org/, as well as between LINAGORA and LINAGORA.com, and (iii) refrain from infringing LINAGORA
 * intellectual property rights over its trademarks and commercial brands. Other Additional Terms apply, see
 * <http://www.linagora.com/licenses/> for more details.
 *
 * This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied
 * warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU Affero General Public License for more
 * details.
 *
 * You should have received a copy of the GNU Affero General Public License and its applicable Additional Terms for
 * LinID Identity Manager along with this program. If not, see <http://www.gnu.org/licenses/> for the GNU Affero
 * General Public License version 3 and <http://www.linagora.com/licenses/> for the Additional Terms applicable to the
 * LinID Identity Manager software.
 */

package io.github.linagora.linid.im.api.service;

import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.persistence.interceptor.RlsInterceptor;
import io.github.linagora.linid.im.api.persistence.model.AccountApplicationRightView;
import io.github.linagora.linid.im.api.persistence.model.AccountApplicationRightViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.repository.AccountApplicationRightViewRepository;
import io.github.linagora.linid.im.corelib.exception.ApiException;
import io.github.linagora.linid.im.corelib.i18n.I18nMessage;
import io.github.zorin95670.specification.SpringQueryFilterSpecification;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Default implementation of {@link ComputedRightService}.
 */
@Service
@Transactional(readOnly = true)
@RequiredArgsConstructor
public class ComputedRightServiceImpl implements ComputedRightService {

    /**
     * Order appended to the sort asked by the caller, so that the applications of an account always come in the same
     * order: by name, then by identifier.
     */
    private static final Sort APPLICATIONS_TIE_BREAK_SORT = Sort.by("name", "id");

    /**
     * Read-only repository for the computed rights of the accounts on the applications.
     */
    private final AccountApplicationRightViewRepository accountApplicationRightViewRepository;

    /**
     * Service checking that an account exists and that the caller reads it.
     */
    private final AccountService accountService;

    /**
     * Interceptor setting the RLS context of the calling user for the current transaction.
     */
    private final RlsInterceptor rlsInterceptor;

    @Override
    public Page<AccountApplicationRightView> findAllByAccountId(final UserPrincipal userPrincipal,
                                                                final UUID accountId,
                                                                final AccountApplicationRightViewQueryFilterDto filters,
                                                                final Pageable pageable) {
        rlsInterceptor.securize(userPrincipal);

        accountService.existsById(userPrincipal, accountId);

        // A caller reading the account without reading its computed rights, such as a manager of one of its groups,
        // gets the same answer as for an account they cannot read.
        if (!accountApplicationRightViewRepository.readsAccountRights(accountId)) {
            throw new ApiException(
                HttpStatus.NOT_FOUND.value(),
                I18nMessage.of("error.account.not_found", Map.of("id", accountId.toString()))
            );
        }

        filters.setAccountId(List.of(accountId.toString()));

        var specification = new SpringQueryFilterSpecification<>(AccountApplicationRightView.class, filters);

        return accountApplicationRightViewRepository.findAll(specification,
            withTieBreak(pageable, APPLICATIONS_TIE_BREAK_SORT));
    }

    /**
     * Appends a tie-break order to the sort asked by the caller, so that the pages neither repeat nor skip a row.
     *
     * @param pageable  the pagination asked by the caller
     * @param tieBreak  the order appended to the sort of the caller
     * @return the pagination with the completed sort
     */
    private Pageable withTieBreak(final Pageable pageable, final Sort tieBreak) {
        var sort = pageable.getSort().and(tieBreak);

        if (pageable.isPaged()) {
            return PageRequest.of(pageable.getPageNumber(), pageable.getPageSize(), sort);
        }

        return Pageable.unpaged(sort);
    }
}
