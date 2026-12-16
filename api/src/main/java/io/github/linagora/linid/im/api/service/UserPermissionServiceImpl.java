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

import io.github.linagora.linid.im.api.model.user.UserPermissionsDTO;
import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.persistence.interceptor.RlsInterceptor;
import io.github.linagora.linid.im.api.persistence.model.AccountPermissionViewProjection;
import io.github.linagora.linid.im.api.persistence.model.AccountPermissionTypeEnum;
import io.github.linagora.linid.im.api.persistence.repository.AccountPermissionViewRepository;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Default implementation of {@link UserPermissionService}.
 */
@Service
@RequiredArgsConstructor
public class UserPermissionServiceImpl implements UserPermissionService {

    /**
     * Read-only repository for the account permissions view.
     */
    private final AccountPermissionViewRepository accountPermissionViewRepository;

    /**
     * Interceptor setting the RLS context of the calling user for the current transaction.
     */
    private final RlsInterceptor rlsInterceptor;

    /**
     * {@inheritDoc}
     *
     * <p>The view is always filtered on the account of the caller: row-level security alone would let an
     * administrators manager read the global roles of other accounts. The SUPER_ADMIN is not stored, so its flag
     * comes from the authenticated user.</p>
     */
    @Override
    @Transactional(readOnly = true)
    public UserPermissionsDTO findByUser(final UserPrincipal userPrincipal) {
        rlsInterceptor.securize(userPrincipal);

        var permissions = accountPermissionViewRepository.findAllByAccountId(userPrincipal.getId());

        return UserPermissionsDTO.builder()
            .accountId(userPrincipal.getId())
            .superAdmin(userPrincipal.isSuperAdmin())
            .globalRoles(valuesOf(permissions, AccountPermissionTypeEnum.GLOBAL_ROLE))
            .organizationalUnitIds(idsOf(permissions, AccountPermissionTypeEnum.ORGANIZATIONAL_UNIT))
            .groupIds(idsOf(permissions, AccountPermissionTypeEnum.GROUP))
            .applicationIds(idsOf(permissions, AccountPermissionTypeEnum.APPLICATION))
            .build();
    }

    /**
     * Returns the values of the permissions of the given type, in their order.
     *
     * @param permissions the permissions of the account
     * @param type        the type of the permissions to keep
     * @return the values of the permissions of this type, empty when there is none
     */
    private static List<String> valuesOf(final List<AccountPermissionViewProjection> permissions,
                                         final AccountPermissionTypeEnum type) {
        return permissions.stream()
            .filter(permission -> permission.type() == type)
            .map(AccountPermissionViewProjection::value)
            .toList();
    }

    /**
     * Returns the identifiers held by the permissions of the given type, in their order.
     *
     * @param permissions the permissions of the account
     * @param type        the type of the permissions to keep, whose value is an identifier
     * @return the identifiers of the permissions of this type, empty when there is none
     */
    private static List<UUID> idsOf(final List<AccountPermissionViewProjection> permissions,
                                    final AccountPermissionTypeEnum type) {
        return valuesOf(permissions, type).stream()
            .map(UUID::fromString)
            .toList();
    }
}
