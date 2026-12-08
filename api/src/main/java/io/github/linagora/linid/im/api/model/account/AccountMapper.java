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

package io.github.linagora.linid.im.api.model.account;

import io.github.linagora.linid.im.api.model.common.CommonMapper;
import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.persistence.model.Account;
import io.github.linagora.linid.im.api.persistence.model.AccountDistinctView;
import io.github.linagora.linid.im.api.persistence.model.AccountSearchResultProjection;
import io.github.linagora.linid.im.api.persistence.model.AccountView;
import java.util.UUID;
import org.mapstruct.CollectionMappingStrategy;
import org.mapstruct.Mapper;
import org.mapstruct.Mapping;
import org.mapstruct.MappingTarget;
import org.mapstruct.NullValuePropertyMappingStrategy;

/**
 * MapStruct mapper for converting between {@link Account} entity and {@link AccountDTO}.
 */
@Mapper(componentModel = "spring", uses = CommonMapper.class,
    collectionMappingStrategy = CollectionMappingStrategy.TARGET_IMMUTABLE)
public interface AccountMapper {

    /**
     * Creates a new {@link Account} entity from an {@link AccountRecord} and the calling principal.
     *
     * <p>Only the fields present in the record ({@code externalId}, {@code lastname}, {@code
     * firstname}, {@code email}, {@code extraParameters} defaulting to an empty map) and the
     * principal's identifier ({@code createdBy}, {@code updatedBy}) are mapped.
     * {@code validityPeriod} is intentionally omitted — it is stored in the companion
     * {@code account_status} row, not on the account itself.
     *
     * @param record        the creation request record
     * @param userPrincipal the authenticated principal performing the creation
     * @return a partially populated {@link Account} entity
     */
    @Mapping(target = "id", ignore = true)
    @Mapping(target = "insertDate", ignore = true)
    @Mapping(target = "updateDate", ignore = true)
    @Mapping(target = "createdBy", source = "userPrincipal.id")
    @Mapping(target = "updatedBy", source = "userPrincipal.id")
    @Mapping(target = "email", source = "record.email")
    @Mapping(target = "extraParameters", source = "record.extraParameters",
        defaultExpression = "java(new java.util.HashMap<>())")
    Account toAccount(AccountRecord record, UserPrincipal userPrincipal);

    /**
     * Applies the editable fields of an {@link AccountUpdateRecord} to an existing {@link Account}
     * entity.
     *
     * <p>Only {@code lastname}, {@code firstname}, {@code email}, {@code extraParameters} and the
     * updater's identifier ({@code updatedBy}) are written; every other field, including
     * {@code externalId} and the audit timestamps managed by the database, is left untouched.
     * {@code extraParameters} is only written when present in the record, so callers that do not
     * send it — such as the profile panel edition dialog — preserve the stored value.</p>
     *
     * @param account   the persisted entity to update
     * @param record    the update request record
     * @param updatedBy the identifier of the principal performing the update
     */
    @Mapping(target = "id", ignore = true)
    @Mapping(target = "extraParameters", source = "record.extraParameters",
        nullValuePropertyMappingStrategy = NullValuePropertyMappingStrategy.IGNORE)
    @Mapping(target = "createdBy", ignore = true)
    @Mapping(target = "insertDate", ignore = true)
    @Mapping(target = "updateDate", ignore = true)
    @Mapping(target = "externalId", ignore = true)
    @Mapping(target = "lastname", source = "record.lastname")
    @Mapping(target = "firstname", source = "record.firstname")
    @Mapping(target = "email", source = "record.email")
    @Mapping(target = "updatedBy", source = "updatedBy")
    void applyUpdate(@MappingTarget Account account, AccountUpdateRecord record, UUID updatedBy);

    /**
     * Converts an {@link Account} entity to an {@link AccountDTO}.
     *
     * @param account the account entity
     * @return the corresponding DTO
     */
    AccountDTO toDTO(Account account);

    /**
     * Converts an {@link AccountView} entity to an {@link AccountViewDTO}.
     *
     * @param accountView the account view entity
     * @return the corresponding DTO
     */
    AccountViewDTO toDTO(AccountView accountView);

    /**
     * Converts an {@link AccountDistinctView} entity to an {@link AccountViewDTO}.
     *
     * <p>This mapping is used for account view queries where the account data may be enriched
     * with organizational unit information.
     *
     * @param accountView the distinct account view entity.
     * @return the corresponding account view DTO.
     */
    AccountViewDTO toDTO(AccountDistinctView accountView);

    /**
     * Converts an account found by a search to an {@link AccountSearchResultDTO}.
     *
     * @param result the account found by the search
     * @return the corresponding DTO, holding the identity of the account only
     */
    AccountSearchResultDTO toDTO(AccountSearchResultProjection result);
}
